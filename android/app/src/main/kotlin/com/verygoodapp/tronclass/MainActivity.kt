package com.verygoodapp.tronclass

import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import android.app.Activity
import android.app.DownloadManager
import android.content.ActivityNotFoundException
import android.content.Context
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
                    val url = requireNotNull(call.argument<String>("url")).trim()
                    val fileName = requireNotNull(call.argument<String>("fileName")).trim()
                    val title = call.argument<String>("title")?.takeIf { it.isNotBlank() }
                        ?: "TronClass Plus 更新"
                    require(url.startsWith("https://")) { "下载地址无效" }
                    require(
                        !fileName.contains("/") &&
                            !fileName.contains("\\") &&
                            fileName.endsWith(".apk", ignoreCase = true)
                    ) { "安装包名称无效" }
                    val extDownload = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
                        ?: throw IllegalStateException("外部下载目录不可用")
                    val updatesDir = File(extDownload, "updates").apply { mkdirs() }
                    updatesDir.listFiles()?.forEach { existing ->
                        if (existing.isFile && existing.extension.equals("apk", ignoreCase = true)) {
                            existing.delete()
                        }
                    }
                    val request = DownloadManager.Request(Uri.parse(url)).apply {
                        setTitle(title)
                        setDescription("正在后台下载新版本安装包")
                        setMimeType("application/vnd.android.package-archive")
                        setNotificationVisibility(
                            DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED
                        )
                        setAllowedOverMetered(true)
                        setAllowedOverRoaming(true)
                        setDestinationInExternalFilesDir(
                            this@MainActivity,
                            Environment.DIRECTORY_DOWNLOADS,
                            "updates/$fileName"
                        )
                    }
                    val dm = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
                    val id = dm.enqueue(request)
                    result.success(mapOf(
                        "downloadId" to id,
                        "filePath" to File(updatesDir, fileName).canonicalPath
                    ))
                }
                "queryDownloadStatus" -> {
                    val id = requireNotNull(call.argument<Number>("downloadId")).toLong()
                    val dm = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
                    val statusMap = dm.query(DownloadManager.Query().setFilterById(id))?.use { cursor ->
                        if (!cursor.moveToFirst()) {
                            mapOf(
                                "status" to "missing",
                                "received" to 0L,
                                "total" to 0L,
                                "filePath" to "",
                                "reason" to 0
                            )
                        } else {
                            val statusIdx = cursor.getColumnIndex(DownloadManager.COLUMN_STATUS)
                            val receivedIdx = cursor.getColumnIndex(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)
                            val totalIdx = cursor.getColumnIndex(DownloadManager.COLUMN_TOTAL_SIZE_BYTES)
                            val reasonIdx = cursor.getColumnIndex(DownloadManager.COLUMN_REASON)
                            val uriIdx = cursor.getColumnIndex(DownloadManager.COLUMN_LOCAL_URI)
                            val rawStatus = if (statusIdx >= 0) cursor.getInt(statusIdx) else -1
                            val status = when (rawStatus) {
                                DownloadManager.STATUS_PENDING -> "pending"
                                DownloadManager.STATUS_RUNNING -> "running"
                                DownloadManager.STATUS_PAUSED -> "paused"
                                DownloadManager.STATUS_SUCCESSFUL -> "successful"
                                DownloadManager.STATUS_FAILED -> "failed"
                                else -> "missing"
                            }
                            val received = if (receivedIdx >= 0) cursor.getLong(receivedIdx) else 0L
                            val total = if (totalIdx >= 0) cursor.getLong(totalIdx) else 0L
                            val reason = if (reasonIdx >= 0) cursor.getInt(reasonIdx) else 0
                            val localUri = if (uriIdx >= 0) cursor.getString(uriIdx) ?: "" else ""
                            val filePath = if (localUri.startsWith("file://")) {
                                Uri.parse(localUri).path ?: ""
                            } else {
                                ""
                            }
                            mapOf(
                                "status" to status,
                                "received" to received,
                                "total" to total,
                                "filePath" to filePath,
                                "reason" to reason
                            )
                        }
                    } ?: mapOf(
                        "status" to "missing",
                        "received" to 0L,
                        "total" to 0L,
                        "filePath" to "",
                        "reason" to 0
                    )
                    result.success(statusMap)
                }
                "cancelBackgroundDownload" -> {
                    val id = requireNotNull(call.argument<Number>("downloadId")).toLong()
                    val dm = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
                    dm.remove(id)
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

    private companion object {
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
