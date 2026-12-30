import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/data/downloaded_files_storage.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';

class OrgBulletinsPage extends StatefulWidget {
  const OrgBulletinsPage({super.key, required this.api});

  final TronFullApiService api;

  @override
  State<OrgBulletinsPage> createState() => _OrgBulletinsPageState();
}

class _OrgBulletinsPageState extends State<OrgBulletinsPage> {
  bool _loading = false;
  String _error = '';
  List<TronBulletin> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final list = await widget.api.getOrgBulletins();
      if (!mounted) return;
      setState(() => _items = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '加载学校公告失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('学校公告')),
        body: RefreshIndicator(
          color: TronColors.primary,
          onRefresh: _load,
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: TronColors.primary),
                )
              : _error.isNotEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 40),
                        TronErrorView(message: _error, onRetry: _load),
                      ],
                    )
                  : _items.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 48),
                            TronEmptyView(
                              message: '暂无学校公告',
                              icon: Icons.campaign_outlined,
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final b = _items[i];
                            return TronCard(
                              onTap: () {
                                widget.api.markOrgBulletinRead(b.id);
                                Get.to(
                                  () => BulletinDetailPage(
                                    bulletin: b,
                                    api: widget.api,
                                  ),
                                );
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (b.isTop) ...[
                                        const TronTag(
                                          label: '置顶',
                                          color: TronColors.danger,
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Expanded(
                                        child: Text(
                                          b.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: TronTheme.titleColor(context),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  if (b.content.isNotEmpty)
                                    Text(
                                      TronFormat.stripHtml(b.content),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: TronTheme.subtitleColor(context),
                                      ),
                                    ),
                                  const SizedBox(height: 6),
                                  Text(
                                    [
                                      if (b.authorName.isNotEmpty) b.authorName,
                                      if (b.createdAt != null)
                                        TronFormat.dateTime(b.createdAt),
                                    ].join(' · '),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: TronTheme.infoColor(context),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
        ),
      ),
    );
  }
}

class BulletinDetailPage extends StatelessWidget {
  const BulletinDetailPage({super.key, required this.bulletin, this.api});

  final TronBulletin bulletin;
  final TronFullApiService? api;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('公告详情')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TronCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bulletin.title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: TronTheme.titleColor(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    [
                      if (bulletin.authorName.isNotEmpty) bulletin.authorName,
                      if (bulletin.createdAt != null)
                        TronFormat.dateTime(bulletin.createdAt),
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 12,
                      color: TronTheme.infoColor(context),
                    ),
                  ),
                  const Divider(height: 24),
                  TronHtmlText(html: bulletin.content),
                  if (bulletin.uploads.isNotEmpty && api != null) ...[
                    const SizedBox(height: 18),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Text(
                      '附件（${bulletin.uploads.length}）',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: TronTheme.titleColor(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...bulletin.uploads.map(
                      (u) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.insert_drive_file_outlined,
                          color: TronColors.primary,
                        ),
                        title: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: u.sizeLabel.isNotEmpty ? Text(u.sizeLabel) : null,
                        trailing: IconButton(
                          icon: const Icon(Icons.download_outlined),
                          onPressed: () async {
                            final record =
                                await DownloadedFilesStorage
                                    .downloadWithFeedback(
                              context,
                              task: () async {
                                final url = u.downloadUrl.isNotEmpty
                                    ? u.downloadUrl
                                    : await api!.getUploadDownloadUrl(u.id);
                                if (url == null) {
                                  toastFailure0('暂时无法获取下载地址');
                                  return null;
                                }
                                final bytes = await api!.downloadBytes(url);
                                return DownloadedFilesStorage.saveBytes(
                                  fileName: u.name,
                                  bytes: bytes,
                                  sourceLabel: '公告附件',
                                );
                              },
                            );
                            if (record != null && context.mounted) {
                              await DownloadedFilesStorage
                                  .showDownloadCompleteSheet(context, record);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
