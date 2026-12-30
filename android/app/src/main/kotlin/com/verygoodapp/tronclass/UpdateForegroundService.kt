package com.verygoodapp.tronclass

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import java.io.File

/**
 * 轻量前台保活服务：用于版本更新下载期间保持进程存活，并在通知栏实时展示
 * 下载进度、速度、校验状态以及下载完成后的「点击立即安装」通知。
 */
class UpdateForegroundService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel()
        when (intent?.action) {
            ACTION_START -> {
                val version = intent.getStringExtra(EXTRA_VERSION).orEmpty()
                val title = if (version.isNotBlank()) {
                    "正在下载 TronClass Plus v$version"
                } else {
                    "正在下载 TronClass Plus 更新"
                }
                startForegroundSafely(
                    buildProgressNotification(
                        title = title,
                        content = "正在准备极速下载线路…",
                        downloaded = 0L,
                        total = 0L,
                        indeterminate = true,
                    ),
                )
            }
            ACTION_PROGRESS -> {
                val downloaded = intent.getLongExtra(EXTRA_DOWNLOADED, 0L)
                val total = intent.getLongExtra(EXTRA_TOTAL, 0L)
                val verifying = intent.getBooleanExtra(EXTRA_VERIFYING, false)
                val sourceLabel = intent.getStringExtra(EXTRA_SOURCE_LABEL).orEmpty()
                val speed = intent.getLongExtra(EXTRA_SPEED, 0L)
                val content = if (verifying) {
                    "正在校验安装包完整性（SHA-256）…"
                } else {
                    buildString {
                        if (total > 0L) {
                            val pct = ((downloaded * 100L) / total).coerceIn(0L, 100L)
                            append("$pct% · ${formatSize(downloaded)} / ${formatSize(total)}")
                        } else if (downloaded > 0L) {
                            append("已下载 ${formatSize(downloaded)}")
                        } else {
                            append(sourceLabel.ifBlank { "正在测速优选最快线路…" })
                        }
                        if (speed > 0L) {
                            append(" · ${formatSpeed(speed)}")
                        }
                        if (sourceLabel.isNotBlank() && downloaded > 0L) {
                            append(" · $sourceLabel")
                        }
                    }
                }
                val notification = buildProgressNotification(
                    title = if (verifying) "正在校验安装包" else "正在下载 TronClass Plus 更新",
                    content = content,
                    downloaded = downloaded,
                    total = total,
                    indeterminate = verifying || total <= 0L,
                )
                runCatching {
                    notificationManager().notify(PROGRESS_NOTIFICATION_ID, notification)
                }
            }
            ACTION_COMPLETE -> {
                val filePath = intent.getStringExtra(EXTRA_FILE_PATH).orEmpty()
                val version = intent.getStringExtra(EXTRA_VERSION).orEmpty()
                stopForegroundSafely()
                postCompleteNotification(filePath, version)
                stopSelf()
            }
            ACTION_STOP -> {
                stopForegroundSafely()
                runCatching { notificationManager().cancel(PROGRESS_NOTIFICATION_ID) }
                stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    private fun startForegroundSafely(notification: Notification) {
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    PROGRESS_NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                )
            } else {
                startForeground(PROGRESS_NOTIFICATION_ID, notification)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun stopForegroundSafely() {
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                stopForeground(true)
            }
        }
    }

    private fun buildProgressNotification(
        title: String,
        content: String,
        downloaded: Long,
        total: Long,
        indeterminate: Boolean,
    ): Notification {
        val openAppIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val contentPending = if (openAppIntent != null) {
            PendingIntent.getActivity(
                this,
                0,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        } else {
            null
        }
        val max = if (total > 0L) 100 else 0
        val progress = if (total > 0L) {
            ((downloaded * 100L) / total).toInt().coerceIn(0, 100)
        } else {
            0
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(content)
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setProgress(max, progress, indeterminate)
            .apply {
                if (contentPending != null) setContentIntent(contentPending)
            }
            .build()
    }

    private fun postCompleteNotification(filePath: String, version: String) {
        if (filePath.isBlank()) return
        val file = File(filePath)
        if (!file.isFile) return
        val installPending = runCatching {
            val uri = FileProvider.getUriForFile(
                this,
                "${applicationContext.packageName}.update.fileprovider",
                file,
            )
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_ACTIVITY_NEW_TASK,
                )
            }
            PendingIntent.getActivity(
                this,
                1,
                installIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }.getOrNull()

        val title = if (version.isNotBlank()) {
            "TronClass Plus v$version 下载完成"
        } else {
            "TronClass Plus 新版本下载完成"
        }
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle(title)
            .setContentText("点击立即安装")
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .apply {
                if (installPending != null) setContentIntent(installPending)
            }
            .build()
        runCatching {
            notificationManager().notify(COMPLETE_NOTIFICATION_ID, notification)
        }
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        runCatching {
            val manager = notificationManager()
            if (manager.getNotificationChannel(CHANNEL_ID) != null) return
            val channel = NotificationChannel(
                CHANNEL_ID,
                "应用更新下载",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "展示 TronClass Plus 新版本下载进度与完成提醒"
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun notificationManager(): NotificationManager =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    companion object {
        private const val CHANNEL_ID = "tronclass_app_update"
        private const val PROGRESS_NOTIFICATION_ID = 0x2013
        private const val COMPLETE_NOTIFICATION_ID = 0x2014

        private const val ACTION_START = "com.verygoodapp.tronclass.update.START"
        private const val ACTION_PROGRESS = "com.verygoodapp.tronclass.update.PROGRESS"
        private const val ACTION_COMPLETE = "com.verygoodapp.tronclass.update.COMPLETE"
        private const val ACTION_STOP = "com.verygoodapp.tronclass.update.STOP"

        private const val EXTRA_VERSION = "version"
        private const val EXTRA_DOWNLOADED = "downloaded"
        private const val EXTRA_TOTAL = "total"
        private const val EXTRA_VERIFYING = "verifying"
        private const val EXTRA_SOURCE_LABEL = "sourceLabel"
        private const val EXTRA_SPEED = "speed"
        private const val EXTRA_FILE_PATH = "filePath"

        fun start(context: Context, version: String) {
            val intent = Intent(context, UpdateForegroundService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_VERSION, version)
            }
            runCatching {
                ContextCompat.startForegroundService(context, intent)
            }
        }

        fun updateProgress(
            context: Context,
            downloaded: Long,
            total: Long,
            verifying: Boolean,
            sourceLabel: String,
            speedBytesPerSec: Long,
        ) {
            val intent = Intent(context, UpdateForegroundService::class.java).apply {
                action = ACTION_PROGRESS
                putExtra(EXTRA_DOWNLOADED, downloaded)
                putExtra(EXTRA_TOTAL, total)
                putExtra(EXTRA_VERIFYING, verifying)
                putExtra(EXTRA_SOURCE_LABEL, sourceLabel)
                putExtra(EXTRA_SPEED, speedBytesPerSec)
            }
            runCatching { context.startService(intent) }
        }

        fun complete(context: Context, filePath: String, version: String) {
            val intent = Intent(context, UpdateForegroundService::class.java).apply {
                action = ACTION_COMPLETE
                putExtra(EXTRA_FILE_PATH, filePath)
                putExtra(EXTRA_VERSION, version)
            }
            runCatching { context.startService(intent) }
        }

        fun stop(context: Context) {
            val intent = Intent(context, UpdateForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            runCatching { context.startService(intent) }
        }

        private fun formatSize(bytes: Long): String {
            if (bytes < 1024L) return "${bytes}B"
            if (bytes < 1024L * 1024L) return String.format("%.0f KB", bytes / 1024.0)
            return String.format("%.1f MB", bytes / (1024.0 * 1024.0))
        }

        private fun formatSpeed(bytesPerSec: Long): String {
            if (bytesPerSec < 1024L) return "${bytesPerSec} B/s"
            if (bytesPerSec < 1024L * 1024L) return String.format("%.0f KB/s", bytesPerSec / 1024.0)
            return String.format("%.1f MB/s", bytesPerSec / (1024.0 * 1024.0))
        }
    }
}
