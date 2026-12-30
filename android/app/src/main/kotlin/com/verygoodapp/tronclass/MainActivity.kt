package com.verygoodapp.tronclass

import java.io.ByteArrayOutputStream
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.KeyStore
import java.security.MessageDigest
import java.util.concurrent.Callable
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import android.provider.OpenableColumns
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * 用系统的文件选择器读写文件。
 *
 * 现成的插件（file_picker / file_selector）都要求 AGP 把 Kotlin 内建打开，
 * 而这个工程里一堆插件还在自己 apply KGP，开了会连锁炸；所以这点活自己干：
 * 交给系统的 SAF，选哪个文件、存到哪个目录都由用户决定，App 本身不需要
 * 任何存储权限。
 */
class MainActivity : FlutterActivity() {

    private var pendingResult: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_CHANNEL)
            .setMethodCallHandler { call, result -> handleUpdate(call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handle(call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, KEYSTORE_CHANNEL)
            .setMethodCallHandler { call, result -> handleKeystore(call, result) }
    }

    @Suppress("DEPRECATION")
    private fun handleUpdate(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getAppInfo" -> {
                    val info = packageManager.getPackageInfo(packageName, 0)
                    val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        info.longVersionCode
                    } else {
                        info.versionCode.toLong()
                    }
                    result.success(mapOf(
                        "versionName" to (info.versionName ?: ""),
                        "versionCode" to code,
                        "supportedAbis" to Build.SUPPORTED_ABIS.toList()
                    ))
                }
                "canInstallPackages" -> result.success(
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                        packageManager.canRequestPackageInstalls()
                )
                "openInstallPermissionSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startActivity(Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                    result.success(true)
                }
                "startBackgroundDownload" -> {
                    val fileName = requireNotNull(call.argument<String>("fileName")).trim()
                    val version = call.argument<String>("version")?.trim().orEmpty()
                    val expectedSize = call.argument<Number>("expectedSize")?.toLong() ?: 0L
                    val expectedSha256 = call.argument<String>("expectedSha256")?.trim().orEmpty()
                    val rawUrls = call.argument<List<String>>("urls").orEmpty()
                    val rawLabels = call.argument<List<String>>("labels").orEmpty()
                    val fallbackUrl = call.argument<String>("url")?.trim().orEmpty()

                    val candidates = mutableListOf<Pair<String, String>>()
                    if (rawUrls.isNotEmpty()) {
                        rawUrls.forEachIndexed { idx, candidateUrl ->
                            val u = candidateUrl.trim()
                            if (u.isNotEmpty()) {
                                val label = rawLabels.getOrNull(idx)?.trim()
                                    ?.takeIf { it.isNotEmpty() } ?: "加速线路"
                                candidates.add(u to label)
                            }
                        }
                    } else if (fallbackUrl.isNotEmpty()) {
                        candidates.add(fallbackUrl to "默认线路")
                    }

                    require(candidates.isNotEmpty()) { "下载地址为空" }
                    candidates.forEach { (candidateUrl, _) ->
                        require(candidateUrl.startsWith("https://")) { "下载地址无效" }
                    }
                    require(
                        !fileName.contains("/") &&
                            !fileName.contains("\\") &&
                            fileName.endsWith(".apk", ignoreCase = true)
                    ) { "安装包名称无效" }

                    val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
                    val finalFile = File(updatesDir, fileName)
                    val tempFile = File(updatesDir, "$fileName.part")
                    // 清理旧版本安装包与旧临时文件，保留同版本 .part 以支持断点续传。
                    updatesDir.listFiles()?.forEach { existing ->
                        if (existing.isFile &&
                            existing.name != finalFile.name &&
                            existing.name != tempFile.name
                        ) {
                            existing.delete()
                        }
                    }

                    val downloadId = nextDownloadId.getAndIncrement()
                    val job = DownloadJob(
                        id = downloadId,
                        total = expectedSize,
                        filePath = finalFile.canonicalPath,
                    )
                    activeJobs[downloadId] = job

                    UpdateForegroundService.start(applicationContext, version)

                    val appCtx = applicationContext
                    val worker = Thread {
                        runSmartDownload(
                            context = appCtx,
                            job = job,
                            candidates = candidates,
                            finalFile = finalFile,
                            tempFile = tempFile,
                            version = version,
                            expectedSize = expectedSize,
                            expectedSha256 = expectedSha256,
                        )
                    }.apply {
                        isDaemon = true
                        name = "tronclass-update-$downloadId"
                    }
                    job.thread = worker
                    worker.start()

                    result.success(mapOf(
                        "downloadId" to downloadId,
                        "filePath" to finalFile.canonicalPath,
                    ))
                }
                "queryDownloadStatus" -> {
                    val id = requireNotNull(call.argument<Number>("downloadId")).toLong()
                    val job = activeJobs[id]
                    if (job == null) {
                        result.success(mapOf(
                            "status" to "missing",
                            "received" to 0L,
                            "total" to 0L,
                            "speed" to 0L,
                            "sourceLabel" to "",
                            "filePath" to "",
                            "errorMessage" to "",
                            "reason" to 0,
                        ))
                    } else {
                        result.success(job.toStatusMap())
                    }
                }
                "cancelBackgroundDownload" -> {
                    val id = requireNotNull(call.argument<Number>("downloadId")).toLong()
                    activeJobs[id]?.let { job ->
                        job.cancelled.set(true)
                        job.thread?.interrupt()
                        job.status = "failed"
                        job.errorMessage = "已取消下载"
                    }
                    UpdateForegroundService.stop(applicationContext)
                    result.success(true)
                }
                "installApk" -> {
                    val file = File(requireNotNull(call.argument<String>("path"))).canonicalFile
                    val cacheUpdatesDir = File(cacheDir, "updates").canonicalFile
                    val externalUpdatesDir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
                        ?.let { File(it, "updates").canonicalFile }
                    val parent = file.parentFile
                    val inAllowedDir = parent == cacheUpdatesDir ||
                        (externalUpdatesDir != null && parent == externalUpdatesDir)
                    require(inAllowedDir &&
                        file.isFile && file.extension.equals("apk", ignoreCase = true)) {
                        "安装包不存在或路径无效"
                    }
                    require(packageManager.getPackageArchiveInfo(file.path, 0)?.packageName == packageName) {
                        "安装包无效或包名不匹配"
                    }
                    val uri = FileProvider.getUriForFile(
                        this, "${applicationContext.packageName}.update.fileprovider", file
                    )
                    val intent = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, "application/vnd.android.package-archive")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                }
                "openLocalFile" -> {
                    val rawPath = call.argument<String>("path")?.trim()
                    if (rawPath.isNullOrEmpty()) {
                        result.error("invalidPath", "文件路径为空", null)
                        return
                    }
                    val src = File(rawPath).canonicalFile
                    val dataDirPrefix = File(applicationInfo.dataDir).canonicalPath + File.separator
                    if (!src.isFile ||
                        !src.path.startsWith(dataDirPrefix) ||
                        src.parentFile?.name != "tronclass_downloads"
                    ) {
                        result.error("invalidPath", "文件路径无效或不在已下载目录内", null)
                        return
                    }
                    val previewDir = File(cacheDir, "open_preview").apply { mkdirs() }
                    val previewFile = File(previewDir, src.name)
                    previewDir.listFiles()?.forEach { existing ->
                        if (existing.isFile && existing.name != previewFile.name) {
                            existing.delete()
                        }
                    }
                    if (!previewFile.exists() ||
                        previewFile.length() != src.length() ||
                        previewFile.lastModified() != src.lastModified()
                    ) {
                        src.copyTo(previewFile, overwrite = true)
                        previewFile.setLastModified(src.lastModified())
                    }
                    val uri = FileProvider.getUriForFile(
                        this, "${applicationContext.packageName}.update.fileprovider", previewFile
                    )
                    val mime = call.argument<String>("mimeType")?.trim()
                        ?.takeIf { it.isNotEmpty() } ?: "*/*"
                    try {
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, mime)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        if (mime != "*/*") {
                            try {
                                val fallbackIntent = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(uri, "*/*")
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(fallbackIntent)
                                result.success(true)
                            } catch (_: ActivityNotFoundException) {
                                result.error("noApp", "未找到可打开此文件的应用，可点击转发给 QQ 或 WPS", null)
                            }
                        } else {
                            result.error("noApp", "未找到可打开此文件的应用，可点击转发给 QQ 或 WPS", null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("updateError", e.message, null)
        }
    }

    private fun handleKeystore(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "wrapKey" -> {
                    val data = call.argument<ByteArray>("data")
                    if (data == null || data.isEmpty()) {
                        result.error("badArgs", "缺少待加密密钥数据", null)
                        return
                    }
                    val cipher = Cipher.getInstance(KEYSTORE_TRANSFORMATION)
                    cipher.init(Cipher.ENCRYPT_MODE, getOrCreateMasterKey())
                    val iv = cipher.iv
                    val encrypted = cipher.doFinal(data)
                    val out = ByteArray(GCM_IV_LENGTH + encrypted.size)
                    System.arraycopy(iv, 0, out, 0, GCM_IV_LENGTH)
                    System.arraycopy(encrypted, 0, out, GCM_IV_LENGTH, encrypted.size)
                    result.success(out)
                }

                "unwrapKey" -> {
                    val data = call.argument<ByteArray>("data")
                    if (data == null || data.size <= GCM_IV_LENGTH) {
                        result.error("badArgs", "密文数据无效", null)
                        return
                    }
                    val iv = data.copyOfRange(0, GCM_IV_LENGTH)
                    val cipherText = data.copyOfRange(GCM_IV_LENGTH, data.size)
                    val cipher = Cipher.getInstance(KEYSTORE_TRANSFORMATION)
                    cipher.init(
                        Cipher.DECRYPT_MODE,
                        getOrCreateMasterKey(),
                        GCMParameterSpec(GCM_TAG_BITS, iv)
                    )
                    result.success(cipher.doFinal(cipherText))
                }

                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("keystoreError", e.message, null)
        }
    }

    private fun getOrCreateMasterKey(): SecretKey {
        val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        val existing = keyStore.getKey(MASTER_KEY_ALIAS, null)
        if (existing is SecretKey) return existing
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        val spec = KeyGenParameterSpec.Builder(
            MASTER_KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        generator.init(spec)
        return generator.generateKey()
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("busy", "上一个文件操作还没结束", null)
            return
        }
        when (call.method) {
            "openDocument" -> {
                pendingResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("*/*")
                startActivityForResult(intent, REQUEST_OPEN)
            }

            "openImage" -> {
                pendingResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("image/*")
                startActivityForResult(intent, REQUEST_OPEN_IMAGE)
            }

            "createDocument" -> {
                val name = call.argument<String>("name") ?: "backup.bin"
                val bytes = call.argument<ByteArray>("bytes")
                if (bytes == null) {
                    result.error("badArgs", "没有要写入的内容", null)
                    return
                }
                pendingResult = result
                pendingBytes = bytes
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("application/octet-stream")
                    .putExtra(Intent.EXTRA_TITLE, name)
                startActivityForResult(intent, REQUEST_CREATE)
            }

            else -> result.notImplemented()
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQUEST_OPEN &&
            requestCode != REQUEST_OPEN_IMAGE &&
            requestCode != REQUEST_CREATE
        ) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        val result = pendingResult
        val bytes = pendingBytes
        pendingResult = null
        pendingBytes = null
        if (result == null) return

        // 用户按了返回：不算失败，回 null 让 Dart 那边安静收场
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }

        try {
            if (requestCode == REQUEST_OPEN || requestCode == REQUEST_OPEN_IMAGE) {
                val maxBytes = if (requestCode == REQUEST_OPEN_IMAGE) {
                    MAX_IMAGE_BYTES
                } else {
                    MAX_DOCUMENT_BYTES
                }
                val maxMb = maxBytes / (1024L * 1024L)
                val knownSize = fileSize(uri)
                if (knownSize != null && knownSize > maxBytes) {
                    result.error("fileTooLarge", "文件过大（最大支持 ${maxMb}MB），请压缩后再试", null)
                    return
                }
                val streamResult = contentResolver.openInputStream(uri)?.use { stream ->
                    readBytesWithLimit(stream, maxBytes)
                }
                if (streamResult == null) {
                    result.error("readFailed", "打不开这个文件", null)
                    return
                }
                result.success(mapOf("name" to displayName(uri), "bytes" to streamResult))
            } else {
                contentResolver.openOutputStream(uri)?.use { it.write(bytes ?: ByteArray(0)) }
                    ?: run {
                        result.error("writeFailed", "写不进这个位置", null)
                        return
                    }
                result.success(mapOf("name" to displayName(uri)))
            }
        } catch (_: FileTooLargeException) {
            val maxMb = (if (requestCode == REQUEST_OPEN_IMAGE) MAX_IMAGE_BYTES else MAX_DOCUMENT_BYTES) / (1024L * 1024L)
            result.error("fileTooLarge", "文件过大（最大支持 ${maxMb}MB），请压缩后再试", null)
        } catch (e: Exception) {
            result.error("ioFailed", e.message, null)
        }
    }

    /** 读取文件大小（若 ContentProvider 提供）。 */
    private fun fileSize(uri: Uri): Long? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)
                ?.use { cursor ->
                    val index = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (index >= 0 && cursor.moveToFirst() && !cursor.isNull(index)) {
                        cursor.getLong(index)
                    } else {
                        null
                    }
                }
        } catch (_: Exception) {
            null
        }
    }

    private class FileTooLargeException : Exception()

    /** 带上限读取输入流，避免未知大小文件导致 OOM。 */
    private fun readBytesWithLimit(input: InputStream, maxBytes: Long): ByteArray {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(16 * 1024)
        var total = 0L
        while (true) {
            val read = input.read(buffer)
            if (read == -1) break
            total += read
            if (total > maxBytes) {
                throw FileTooLargeException()
            }
            out.write(buffer, 0, read)
        }
        return out.toByteArray()
    }

    /** 拿文件在选择器里显示的那个名字，取不到就退回 uri 末段。 */
    private fun displayName(uri: Uri): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0 && cursor.moveToFirst()) return cursor.getString(index)
            }
        return uri.lastPathSegment ?: "未命名"
    }

    private class DownloadJob(
        val id: Long,
        @Volatile var status: String = "probing",
        @Volatile var received: Long = 0L,
        @Volatile var total: Long = 0L,
        @Volatile var speed: Long = 0L,
        @Volatile var sourceLabel: String = "",
        @Volatile var filePath: String = "",
        @Volatile var errorMessage: String = "",
        val cancelled: AtomicBoolean = AtomicBoolean(false),
        @Volatile var thread: Thread? = null,
    ) {
        fun toStatusMap(): Map<String, Any> = mapOf(
            "status" to status,
            "received" to received,
            "total" to total,
            "speed" to speed,
            "sourceLabel" to sourceLabel,
            "filePath" to filePath,
            "errorMessage" to errorMessage,
            "reason" to 0,
        )
    }

    private fun runSmartDownload(
        context: android.content.Context,
        job: DownloadJob,
        candidates: List<Pair<String, String>>,
        finalFile: File,
        tempFile: File,
        version: String,
        expectedSize: Long,
        expectedSha256: String,
    ) {
        try {
            // 1. 同版本完整安装包已存在且校验通过时直接秒装。
            if (finalFile.isFile && finalFile.length() > 0L) {
                val hashOk = expectedSha256.isBlank() ||
                    sha256Hex(finalFile).equals(expectedSha256, ignoreCase = true)
                val sizeOk = expectedSize <= 0L || finalFile.length() == expectedSize
                if (hashOk && sizeOk) {
                    job.received = finalFile.length()
                    job.total = finalFile.length()
                    job.speed = 0L
                    job.sourceLabel = "本地缓存"
                    job.filePath = finalFile.canonicalPath
                    job.status = "successful"
                    UpdateForegroundService.complete(context, finalFile.canonicalPath, version)
                    return
                }
            }

            // 2. 多候选线路并发测速排序（纯 JDK 线程池，零协程依赖）。
            val ordered = if (candidates.size > 1) {
                job.status = "probing"
                job.sourceLabel = "正在测速优选最快线路…"
                UpdateForegroundService.updateProgress(
                    context = context,
                    downloaded = if (tempFile.isFile) tempFile.length() else 0L,
                    total = expectedSize,
                    verifying = false,
                    sourceLabel = job.sourceLabel,
                    speedBytesPerSec = 0L,
                )
                sortCandidatesByLatency(candidates)
            } else {
                candidates
            }

            if (job.cancelled.get()) {
                UpdateForegroundService.stop(context)
                return
            }

            // 3. 依次尝试排序后的线路（全部失败后再补试最快节点 1 次）。
            val attemptList = if (ordered.size > 1) {
                ordered + ordered.first()
            } else {
                ordered
            }

            var downloadedOk = false
            var lastError = "所有下载线路均不可用"
            for ((url, label) in attemptList) {
                if (job.cancelled.get()) break
                try {
                    downloadWithResume(
                        context = context,
                        job = job,
                        rawUrl = url,
                        label = label,
                        tempFile = tempFile,
                        expectedSize = expectedSize,
                    )
                    downloadedOk = true
                    break
                } catch (e: Exception) {
                    if (job.cancelled.get()) break
                    lastError = e.message?.takeIf { it.isNotBlank() } ?: "线路中断"
                }
            }

            if (job.cancelled.get()) {
                UpdateForegroundService.stop(context)
                return
            }

            if (!downloadedOk) {
                job.speed = 0L
                job.errorMessage = lastError
                job.status = "failed"
                UpdateForegroundService.stop(context)
                return
            }

            // 4. 校验安装包完整性（SHA-256）。
            job.status = "verifying"
            job.speed = 0L
            UpdateForegroundService.updateProgress(
                context = context,
                downloaded = tempFile.length(),
                total = if (expectedSize > 0L) expectedSize else tempFile.length(),
                verifying = true,
                sourceLabel = job.sourceLabel,
                speedBytesPerSec = 0L,
            )

            val finalLength = tempFile.length()
            if (finalLength <= 0L || (expectedSize > 0L && finalLength != expectedSize)) {
                tempFile.delete()
                job.errorMessage = "安装包大小不符，请重试下载"
                job.status = "failed"
                UpdateForegroundService.stop(context)
                return
            }

            if (expectedSha256.isNotBlank()) {
                val actualHash = sha256Hex(tempFile)
                if (!actualHash.equals(expectedSha256, ignoreCase = true)) {
                    tempFile.delete()
                    job.errorMessage = "安装包 SHA-256 校验失败，请重试下载"
                    job.status = "failed"
                    UpdateForegroundService.stop(context)
                    return
                }
            }

            if (finalFile.exists()) finalFile.delete()
            if (!tempFile.renameTo(finalFile)) {
                tempFile.copyTo(finalFile, overwrite = true)
                tempFile.delete()
            }

            job.received = finalFile.length()
            job.total = finalFile.length()
            job.filePath = finalFile.canonicalPath
            job.errorMessage = ""
            job.status = "successful"
            UpdateForegroundService.complete(context, finalFile.canonicalPath, version)
        } catch (e: Exception) {
            if (!job.cancelled.get()) {
                job.speed = 0L
                job.errorMessage = e.message?.takeIf { it.isNotBlank() } ?: "下载失败"
                job.status = "failed"
            }
            UpdateForegroundService.stop(context)
        }
    }

    private fun sortCandidatesByLatency(
        candidates: List<Pair<String, String>>,
    ): List<Pair<String, String>> {
        val pool = Executors.newFixedThreadPool(minOf(candidates.size, 5))
        return try {
            val tasks = candidates.mapIndexed { idx, pair ->
                Callable<Triple<Int, Long, Pair<String, String>>> {
                    val latency = probeCandidateLatencyMs(pair.first)
                    Triple(idx, latency, pair)
                }
            }
            val futures = pool.invokeAll(tasks, 3200L, TimeUnit.MILLISECONDS)
            val measured = candidates.mapIndexed { idx, pair ->
                val latency = runCatching {
                    val future = futures[idx]
                    if (future.isDone && !future.isCancelled) {
                        future.get().second
                    } else {
                        Long.MAX_VALUE
                    }
                }.getOrDefault(Long.MAX_VALUE)
                Triple(idx, latency, pair)
            }
            measured
                .sortedWith(compareBy<Triple<Int, Long, Pair<String, String>>> { it.second }.thenBy { it.first })
                .map { it.third }
        } catch (_: Exception) {
            candidates
        } finally {
            pool.shutdownNow()
        }
    }

    private fun probeCandidateLatencyMs(rawUrl: String): Long {
        val start = System.currentTimeMillis()
        var currentUrl = rawUrl
        repeat(6) {
            var conn: HttpURLConnection? = null
            try {
                conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                    instanceFollowRedirects = false
                    requestMethod = "GET"
                    connectTimeout = 2500
                    readTimeout = 2500
                    setRequestProperty("Range", "bytes=0-0")
                    setRequestProperty("User-Agent", "TronClassPlus-Updater/1.0")
                }
                val code = conn.responseCode
                if (code in 301..308 && code != 304) {
                    val location = conn.getHeaderField("Location")?.trim().orEmpty()
                    if (location.isEmpty()) return Long.MAX_VALUE
                    val nextUrl = URL(URL(currentUrl), location).toString()
                    if (!nextUrl.startsWith("https://")) return Long.MAX_VALUE
                    currentUrl = nextUrl
                } else if (code == HttpURLConnection.HTTP_OK || code == HttpURLConnection.HTTP_PARTIAL) {
                    runCatching { conn.inputStream?.read() }
                    return System.currentTimeMillis() - start
                } else {
                    return Long.MAX_VALUE
                }
            } catch (_: Exception) {
                return Long.MAX_VALUE
            } finally {
                runCatching { conn?.disconnect() }
            }
        }
        return Long.MAX_VALUE
    }

    private fun openHttpsConnectionFollowingRedirects(
        rawUrl: String,
        resumeOffset: Long,
    ): HttpURLConnection {
        var currentUrl = rawUrl
        repeat(6) {
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                requestMethod = "GET"
                connectTimeout = 10000
                readTimeout = 20000
                setRequestProperty("User-Agent", "TronClassPlus-Updater/1.0")
                if (resumeOffset > 0L) {
                    setRequestProperty("Range", "bytes=$resumeOffset-")
                }
            }
            val code = conn.responseCode
            if (code in 301..308 && code != 304) {
                val location = conn.getHeaderField("Location")?.trim().orEmpty()
                conn.disconnect()
                if (location.isEmpty()) throw IllegalStateException("重定向地址为空")
                val nextUrl = URL(URL(currentUrl), location).toString()
                if (!nextUrl.startsWith("https://")) {
                    throw IllegalStateException("不支持非 HTTPS 重定向")
                }
                currentUrl = nextUrl
            } else {
                return conn
            }
        }
        throw IllegalStateException("重定向次数过多")
    }

    private fun downloadWithResume(
        context: android.content.Context,
        job: DownloadJob,
        rawUrl: String,
        label: String,
        tempFile: File,
        expectedSize: Long,
    ) {
        var retried416 = false
        while (true) {
            val resumeOffset = if (tempFile.isFile) tempFile.length() else 0L
            val conn = openHttpsConnectionFollowingRedirects(rawUrl, resumeOffset)
            try {
                val code = conn.responseCode
                if (code == 416 && !retried416) {
                    retried416 = true
                    tempFile.delete()
                    continue
                }
                if (code != HttpURLConnection.HTTP_OK && code != HttpURLConnection.HTTP_PARTIAL) {
                    throw IllegalStateException("HTTP $code")
                }
                val append = code == HttpURLConnection.HTTP_PARTIAL && resumeOffset > 0L
                val startBytes = if (append) resumeOffset else 0L
                val contentLength = conn.contentLengthLong
                val resolvedTotal = when {
                    expectedSize > 0L -> expectedSize
                    contentLength > 0L -> startBytes + contentLength
                    else -> 0L
                }

                job.status = "running"
                job.sourceLabel = label
                job.received = startBytes
                job.total = resolvedTotal
                job.speed = 0L

                val buffer = ByteArray(32 * 1024)
                var downloaded = startBytes
                var windowBytes = 0L
                var lastSpeedAt = System.currentTimeMillis()
                var lastNotifyAt = 0L

                conn.inputStream.use { input ->
                    FileOutputStream(tempFile, append).use { output ->
                        while (true) {
                            if (job.cancelled.get()) {
                                throw InterruptedException("已取消下载")
                            }
                            val read = input.read(buffer)
                            if (read == -1) break
                            output.write(buffer, 0, read)
                            downloaded += read
                            windowBytes += read
                            job.received = downloaded

                            val now = System.currentTimeMillis()
                            val elapsedSpeed = now - lastSpeedAt
                            if (elapsedSpeed >= 700L) {
                                job.speed = (windowBytes * 1000L) / elapsedSpeed
                                windowBytes = 0L
                                lastSpeedAt = now
                            }
                            if (now - lastNotifyAt >= 600L) {
                                lastNotifyAt = now
                                UpdateForegroundService.updateProgress(
                                    context = context,
                                    downloaded = downloaded,
                                    total = resolvedTotal,
                                    verifying = false,
                                    sourceLabel = label,
                                    speedBytesPerSec = job.speed,
                                )
                            }
                        }
                        output.flush()
                    }
                }
                job.received = downloaded
                if (resolvedTotal > 0L) job.total = resolvedTotal
                return
            } finally {
                runCatching { conn.disconnect() }
            }
        }
    }

    private fun sha256Hex(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(32 * 1024)
        FileInputStream(file).use { input ->
            while (true) {
                val read = input.read(buffer)
                if (read == -1) break
                digest.update(buffer, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private companion object {
        val nextDownloadId = AtomicLong(1L)
        val activeJobs = ConcurrentHashMap<Long, DownloadJob>()
        const val UPDATE_CHANNEL = "tronclass/app_update"
        const val CHANNEL = "tronclass/storage_access"
        const val KEYSTORE_CHANNEL = "tronclass/secure_keystore"
        const val ANDROID_KEYSTORE = "AndroidKeyStore"
        const val MASTER_KEY_ALIAS = "tronclass_account_master_key"
        const val KEYSTORE_TRANSFORMATION = "AES/GCM/NoPadding"
        const val GCM_IV_LENGTH = 12
        const val GCM_TAG_BITS = 128
        const val REQUEST_OPEN = 0x5AF0
        const val REQUEST_CREATE = 0x5AF1
        const val REQUEST_OPEN_IMAGE = 0x5AF2
        const val MAX_IMAGE_BYTES = 15L * 1024L * 1024L
        const val MAX_DOCUMENT_BYTES = 50L * 1024L * 1024L
    }
}
