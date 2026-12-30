import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/backup/storage_access.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/routes.dart';

class DownloadedFileRecord {
  const DownloadedFileRecord({
    required this.id,
    required this.fileName,
    required this.localPath,
    required this.mimeType,
    required this.sizeBytes,
    this.courseTitle = '',
    this.sourceLabel = '',
    required this.downloadedAt,
  });

  final String id;
  final String fileName;
  final String localPath;
  final String mimeType;
  final int sizeBytes;
  final String courseTitle;
  final String sourceLabel;
  final DateTime downloadedAt;

  String get extension {
    final ext = p.extension(fileName).toLowerCase();
    return ext.startsWith('.') ? ext.substring(1) : ext;
  }

  String get category {
    switch (extension) {
      case 'doc':
      case 'docx':
      case 'txt':
      case 'md':
      case 'rtf':
      case 'xls':
      case 'xlsx':
      case 'csv':
        return 'doc';
      case 'ppt':
      case 'pptx':
      case 'key':
        return 'ppt';
      case 'pdf':
        return 'pdf';
      case 'mp4':
      case 'mov':
      case 'mkv':
      case 'avi':
      case 'webm':
      case 'mp3':
      case 'wav':
      case 'm4a':
      case 'flac':
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'gif':
      case 'webp':
        return 'media';
      case 'zip':
      case 'rar':
      case '7z':
      case 'tar':
      case 'gz':
        return 'archive';
      default:
        return 'other';
    }
  }

  String get sizeLabel {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    if (sizeBytes < 1024 * 1024 * 1024) {
      return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(sizeBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'fileName': fileName,
    'localPath': localPath,
    'mimeType': mimeType,
    'sizeBytes': sizeBytes,
    'courseTitle': courseTitle,
    'sourceLabel': sourceLabel,
    'downloadedAt': downloadedAt.toIso8601String(),
  };

  factory DownloadedFileRecord.fromJson(Map<String, dynamic> json) {
    final rawSize = json['sizeBytes'];
    final size = rawSize is num
        ? rawSize.toInt()
        : int.tryParse('$rawSize') ?? 0;
    final rawDate = json['downloadedAt']?.toString() ?? '';
    return DownloadedFileRecord(
      id: json['id']?.toString() ?? '',
      fileName: json['fileName']?.toString() ?? '',
      localPath: json['localPath']?.toString() ?? '',
      mimeType: json['mimeType']?.toString() ?? 'application/octet-stream',
      sizeBytes: size,
      courseTitle: json['courseTitle']?.toString() ?? '',
      sourceLabel: json['sourceLabel']?.toString() ?? '',
      downloadedAt: DateTime.tryParse(rawDate) ?? DateTime.now(),
    );
  }
}

class DownloadedFilesStorage {
  DownloadedFilesStorage._();

  @visibleForTesting
  static Directory? downloadsDirOverride;

  static const _openChannel = MethodChannel('tronclass/app_update');
  static bool _downloading = false;
  static int _seq = 0;

  static Future<Directory> _resolveDir() async {
    final override = downloadsDirOverride;
    if (override != null) {
      if (!override.existsSync()) {
        await override.create(recursive: true);
      }
      return override;
    }
    final docDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docDir.path, 'tronclass_downloads'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String inferMimeType(String fileName) {
    final ext = p.extension(fileName).toLowerCase();
    switch (ext) {
      case '.docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case '.doc':
        return 'application/msword';
      case '.pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      case '.ppt':
        return 'application/vnd.ms-powerpoint';
      case '.xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case '.xls':
        return 'application/vnd.ms-excel';
      case '.pdf':
        return 'application/pdf';
      case '.zip':
        return 'application/zip';
      case '.rar':
        return 'application/vnd.rar';
      case '.7z':
        return 'application/x-7z-compressed';
      case '.mp4':
        return 'video/mp4';
      case '.mov':
        return 'video/quicktime';
      case '.mkv':
        return 'video/x-matroska';
      case '.mp3':
        return 'audio/mpeg';
      case '.wav':
        return 'audio/wav';
      case '.m4a':
        return 'audio/mp4';
      case '.png':
        return 'image/png';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.gif':
        return 'image/gif';
      case '.webp':
        return 'image/webp';
      case '.txt':
        return 'text/plain';
      case '.md':
        return 'text/markdown';
      case '.csv':
        return 'text/csv';
      default:
        return 'application/octet-stream';
    }
  }

  static String sanitizeFileName(String rawName) {
    var name = rawName.trim();
    // 过滤路径穿越和非法字符（包含 Windows 不允许的字符与控制字符）
    name = name.replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1F]'), '_');
    name = name.replaceAll(RegExp(r'\.{2,}'), '_');
    name = name.replaceAll(RegExp(r'^[\s._]+'), '');
    name = name.replaceAll(RegExp(r'[\s.]+$'), '');
    if (name.isEmpty) {
      return 'download_file';
    }
    return name;
  }

  static (IconData, Color) fileIconFor(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) {
      return (Icons.picture_as_pdf_rounded, TronColors.danger);
    }
    if (lower.endsWith('.ppt') || lower.endsWith('.pptx')) {
      return (Icons.slideshow_rounded, TronColors.score);
    }
    if (lower.endsWith('.doc') || lower.endsWith('.docx')) {
      return (Icons.description_rounded, TronColors.sky);
    }
    if (lower.endsWith('.xls') ||
        lower.endsWith('.xlsx') ||
        lower.endsWith('.csv')) {
      return (Icons.table_chart_rounded, TronColors.success);
    }
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.webm')) {
      return (Icons.video_file_rounded, TronColors.purple);
    }
    if (lower.endsWith('.mp3') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.flac')) {
      return (Icons.audio_file_rounded, TronColors.purple);
    }
    if (lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp')) {
      return (Icons.image_rounded, TronColors.apple);
    }
    if (lower.endsWith('.zip') ||
        lower.endsWith('.rar') ||
        lower.endsWith('.7z') ||
        lower.endsWith('.tar') ||
        lower.endsWith('.gz')) {
      return (Icons.folder_zip_rounded, TronColors.warning);
    }
    return (Icons.insert_drive_file_rounded, TronColors.primary);
  }

  static List<DownloadedFileRecord> _readRawRecords() {
    final raw = getStorage.read(GetStorageKeys.downloadedFiles);
    if (raw is! List) return <DownloadedFileRecord>[];
    final result = <DownloadedFileRecord>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        result.add(DownloadedFileRecord.fromJson(item));
      } else if (item is Map) {
        result.add(
          DownloadedFileRecord.fromJson(Map<String, dynamic>.from(item)),
        );
      }
    }
    return result;
  }

  static Future<void> _writeRecords(List<DownloadedFileRecord> records) async {
    await getStorage.write(
      GetStorageKeys.downloadedFiles,
      records.map((r) => r.toJson()).toList(),
    );
  }

  static Future<DownloadedFileRecord> saveBytes({
    required String fileName,
    required Uint8List bytes,
    String courseTitle = '',
    String sourceLabel = '',
  }) async {
    final dir = await _resolveDir();
    final safeName = sanitizeFileName(fileName);
    final ext = p.extension(safeName);
    final base = ext.isEmpty
        ? safeName
        : safeName.substring(0, safeName.length - ext.length);

    var candidateName = safeName;
    var candidatePath = p.join(dir.path, candidateName);
    var counter = 1;
    while (File(candidatePath).existsSync()) {
      candidateName = '$base ($counter)$ext';
      candidatePath = p.join(dir.path, candidateName);
      counter++;
    }

    final file = File(candidatePath);
    await file.writeAsBytes(bytes, flush: true);

    final now = DateTime.now();
    _seq++;
    final record = DownloadedFileRecord(
      id: '${now.microsecondsSinceEpoch}_$_seq',
      fileName: candidateName,
      localPath: file.path,
      mimeType: inferMimeType(candidateName),
      sizeBytes: bytes.length,
      courseTitle: courseTitle.trim(),
      sourceLabel: sourceLabel.trim(),
      downloadedAt: now,
    );

    final existing = _readRawRecords();
    final next = <DownloadedFileRecord>[
      record,
      ...existing.where((r) => r.localPath != record.localPath),
    ];
    await _writeRecords(next);
    return record;
  }

  static Future<List<DownloadedFileRecord>> listExisting() async {
    final raw = _readRawRecords();
    final alive = raw
        .where((r) => r.localPath.isNotEmpty && File(r.localPath).existsSync())
        .toList();
    alive.sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    if (alive.length != raw.length) {
      await _writeRecords(alive);
    }
    return alive;
  }

  static int cachedCount() {
    final raw = getStorage.read(GetStorageKeys.downloadedFiles);
    if (raw is List) return raw.length;
    return 0;
  }

  static Future<void> deleteRecord(DownloadedFileRecord record) async {
    try {
      final file = File(record.localPath);
      if (file.existsSync()) {
        await file.delete();
      }
    } catch (_) {
      // 忽略文件删除失败，继续清理元数据
    }
    final remaining = _readRawRecords()
        .where((r) => r.id != record.id && r.localPath != record.localPath)
        .toList();
    await _writeRecords(remaining);
  }

  static Future<void> clearAll() async {
    final records = _readRawRecords();
    for (final r in records) {
      try {
        final file = File(r.localPath);
        if (file.existsSync()) {
          await file.delete();
        }
      } catch (_) {}
    }
    try {
      final dir = await _resolveDir();
      if (dir.existsSync()) {
        for (final entity in dir.listSync()) {
          if (entity is File) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
    await _writeRecords(const []);
  }

  static Future<void> openRecord(DownloadedFileRecord record) async {
    if (!File(record.localPath).existsSync()) {
      toastFailure0('本地文件已不存在');
      return;
    }
    if (kIsWeb || !Platform.isAndroid) {
      toastSuccess0('当前平台暂不支持直接打开，已切换为分享');
      await shareRecord(record);
      return;
    }
    try {
      await _openChannel.invokeMethod<bool>('openLocalFile', {
        'path': record.localPath,
        'mimeType': record.mimeType,
      });
    } on PlatformException catch (e) {
      toastFailure0(e.message ?? '无法打开文件，可尝试转发给好友或 WPS');
    } catch (e) {
      toastFailure0('打开文件失败：$e');
    }
  }

  static Future<DownloadedFileRecord?> downloadWithFeedback(
    BuildContext context, {
    required Future<DownloadedFileRecord?> Function() task,
  }) async {
    if (_downloading) {
      toastFailure0('正在下载中，请稍候');
      return null;
    }
    _downloading = true;
    BuildContext? dialogContext;
    var finished = false;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        dialogContext = ctx;
        if (finished) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (ctx.mounted) {
              Navigator.of(ctx).pop();
            }
          });
        }
        return PopScope(
          canPop: false,
          child: AlertDialog(
            content: Row(
              children: [
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: TronColors.primary,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    '正在下载课件…',
                    style: TextStyle(
                      fontSize: 14.5,
                      color: TronTheme.titleColor(ctx),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    try {
      return await task();
    } catch (e) {
      toastFailure0('下载失败：$e');
      return null;
    } finally {
      finished = true;
      _downloading = false;
      final ctx = dialogContext;
      if (ctx != null && ctx.mounted) {
        Navigator.of(ctx).pop();
      }
    }
  }

  static Future<void> shareRecord(DownloadedFileRecord record) =>
      shareRecords([record]);

  static Future<void> shareRecords(List<DownloadedFileRecord> records) async {
    final files = <XFile>[];
    for (final r in records) {
      final file = File(r.localPath);
      if (file.existsSync()) {
        files.add(XFile(r.localPath, mimeType: r.mimeType, name: r.fileName));
      }
    }
    if (files.isEmpty) {
      toastFailure0('本地文件已不存在，无法转发');
      return;
    }
    final subject = files.length == 1
        ? records.firstWhere((r) => File(r.localPath).existsSync()).fileName
        : '分享 ${files.length} 个课件文件';
    await SharePlus.instance.share(
      ShareParams(
        files: files,
        subject: subject,
      ),
    );
  }

  static Future<String?> exportToDevice(DownloadedFileRecord record) async {
    final file = File(record.localPath);
    if (!file.existsSync()) {
      toastFailure0('本地文件已不存在');
      return null;
    }
    final bytes = await file.readAsBytes();
    return StorageAccess.createDocument(name: record.fileName, bytes: bytes);
  }

  static Future<void> showDownloadCompleteSheet(
    BuildContext context,
    DownloadedFileRecord record,
  ) async {
    final fi = fileIconFor(record.fileName);
    final meta = [
      record.sizeLabel,
      if (record.sourceLabel.isNotEmpty) record.sourceLabel,
      if (record.courseTitle.isNotEmpty) record.courseTitle,
    ].join(' · ');

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: TronTheme.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: fi.$2.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(fi.$1, color: fi.$2, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '已保存到「我的下载」',
                          style: TextStyle(
                            fontSize: TronFontSize.caption,
                            color: TronColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          record.fileName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: TronFontSize.body,
                            fontWeight: FontWeight.w600,
                            color: TronTheme.titleColor(ctx),
                          ),
                        ),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: TronFontSize.caption,
                              color: TronTheme.infoColor(ctx),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await openRecord(record);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: TronColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('直接打开预览'),
              ),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await shareRecord(record);
                  } catch (e) {
                    toastFailure0('转发失败：$e');
                  }
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('转发给好友（QQ / 微信等）'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        try {
                          final saved = await exportToDevice(record);
                          if (saved != null) {
                            toastSuccess0('已另存为：$saved');
                          }
                        } catch (e) {
                          toastFailure0('另存失败：$e');
                        }
                      },
                      icon: const Icon(Icons.save_alt_rounded, size: 18),
                      label: const Text('另存到设备'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Get.toNamed(AppRoute.downloadsPage);
                      },
                      icon: const Icon(
                        Icons.download_for_offline_outlined,
                        size: 18,
                      ),
                      label: const Text('打开我的下载'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
