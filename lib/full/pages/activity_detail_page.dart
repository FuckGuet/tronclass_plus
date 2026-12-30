import 'package:flutter/material.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/data/downloaded_files_storage.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/engine/tron_local_engine_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';
import 'package:url_launcher/url_launcher.dart';

class ActivityDetailPage extends StatefulWidget {
  const ActivityDetailPage({
    super.key,
    required this.api,
    required this.activity,
  });

  final TronFullApiService api;
  final TronActivity activity;

  @override
  State<ActivityDetailPage> createState() => _ActivityDetailPageState();
}

class _ActivityDetailPageState extends State<ActivityDetailPage> {
  late TronActivity _activity;
  bool _loading = false;
  bool _readSynced = false;

  @override
  void initState() {
    super.initState();
    _activity = widget.activity;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() => _loading = true);
    try {
      final detail = await widget.api.getActivityDetail(widget.activity.id);
      if (mounted) setState(() => _activity = detail);
      final synced = await widget.api.markActivityRead(detail.id);
      if (mounted && synced) setState(() => _readSynced = true);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _activity;
    final rawLink = (a.data['url'] ?? a.data['link'] ?? '').toString().trim();
    final hasWebLink =
        rawLink.startsWith('http://') || rawLink.startsWith('https://');
    final canFallbackWeb = a.courseId != null && a.courseId! > 0;

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(a.typeLabel),
          actions: [
            if (canFallbackWeb)
              PopupMenuButton<String>(
                tooltip: '更多',
                onSelected: (v) {
                  if (v == 'webview') {
                    TronLocalEnginePage.open(
                      route: _engineRouteFor(a),
                      title: a.title,
                    );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'webview',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.open_in_browser, size: 20),
                      title: Text('网页视图兜底'),
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TronCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TronTag(label: a.typeLabel, color: TronColors.primary),
                      if (_readSynced || a.isRead) ...[
                        const SizedBox(width: 6),
                        const TronTag(
                          label: '已同步阅读',
                          color: TronColors.success,
                        ),
                      ],
                      const SizedBox(width: 8),
                      if (a.endTime != null)
                        Expanded(
                          child: Text(
                            TronFormat.relativeDeadline(a.endTime),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: TronFormat.deadlineColor(a.endTime),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    a.title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: TronTheme.titleColor(context),
                    ),
                  ),
                  if (_loading) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(color: TronColors.primary),
                  ],
                  const Divider(height: 24),
                  TronHtmlText(html: a.description),
                  if (hasWebLink) ...[
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () async {
                          final uri = Uri.tryParse(rawLink);
                          if (uri != null && await canLaunchUrl(uri)) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                            final synced = await widget.api.markActivityRead(
                              a.id,
                            );
                            if (mounted && synced) {
                              setState(() => _readSynced = true);
                            }
                          } else {
                            toastFailure0('无法打开该链接');
                          }
                        },
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('打开外部链接'),
                        style: FilledButton.styleFrom(
                          backgroundColor: TronColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (a.uploads.isNotEmpty) ...[
              const SizedBox(height: 14),
              TronCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TronSectionHeader(title: '课件与附件（${a.uploads.length}）'),
                    const SizedBox(height: 8),
                    ...a.uploads.map(
                      (u) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.description_outlined,
                          color: TronColors.primary,
                        ),
                        title: Text(
                          u.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        ),
                        subtitle: u.sizeLabel.isNotEmpty ? Text(u.sizeLabel) : null,
                        trailing: IconButton(
                          tooltip: '保存附件',
                          icon: const Icon(Icons.download_outlined),
                          onPressed: () => _download(u),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _engineRouteFor(TronActivity a) {
    final cid = a.courseId ?? 0;
    final lower = a.type.toLowerCase();
    if (lower == 'online_video') return '/course/$cid/online-video/${a.id}/info';
    if (lower == 'page') return '/course/$cid/page/${a.id}/info';
    if (lower == 'scorm') return '/course/$cid/scorm/${a.id}/info';
    if (lower == 'questionnaire') return '/course/$cid/questionnaire/${a.id}/info';
    if (lower == 'web_link') return '/course/$cid/web-link/${a.id}/info';
    return '/course/$cid/material/${a.id}/info';
  }

  Future<void> _download(TronUploadItem u) async {
    var synced = false;
    final record = await DownloadedFilesStorage.downloadWithFeedback(
      context,
      task: () async {
        final url = u.downloadUrl.isNotEmpty
            ? u.downloadUrl
            : await widget.api.getUploadDownloadUrl(u.id);
        if (url == null) {
          toastFailure0('暂时无法获取下载地址');
          return null;
        }
        final bytes = await widget.api.downloadBytes(url);
        final saved = await DownloadedFilesStorage.saveBytes(
          fileName: u.name,
          bytes: bytes,
          sourceLabel: '学习活动',
        );
        synced = await widget.api.markActivityRead(
          _activity.id,
          uploadId: u.id,
        );
        return saved;
      },
    );
    if (mounted && synced) setState(() => _readSynced = true);
    if (record != null && mounted) {
      await DownloadedFilesStorage.showDownloadCompleteSheet(context, record);
    }
  }
}
