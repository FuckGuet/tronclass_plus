import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';

class ForumTopicListPage extends StatefulWidget {
  const ForumTopicListPage({
    super.key,
    required this.api,
    required this.category,
  });

  final TronFullApiService api;
  final TronTopicCategory category;

  @override
  State<ForumTopicListPage> createState() => _ForumTopicListPageState();
}

class _ForumTopicListPageState extends State<ForumTopicListPage> {
  bool _loading = false;
  List<TronTopic> _topics = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getTopicsByCategory(widget.category.id);
      if (mounted) setState(() => _topics = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createTopic() async {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('发起新讨论'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: '标题',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: contentCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: '内容',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TronColors.primary),
            onPressed: () => Get.back(result: true),
            child: const Text('发布'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (titleCtrl.text.trim().isEmpty) {
      toastFailure0('标题不能为空');
      return;
    }
    try {
      final sent = await widget.api.createTopic(
        categoryId: widget.category.id,
        title: titleCtrl.text.trim(),
        content: contentCtrl.text.trim(),
      );
      if (sent) {
        toastSuccess0('发布成功');
        _load();
      } else {
        toastFailure0('发布失败');
      }
    } catch (e) {
      toastFailure0('发布失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(title: Text(widget.category.title)),
        floatingActionButton: FloatingActionButton(
          backgroundColor: TronColors.primary,
          foregroundColor: Colors.white,
          onPressed: _createTopic,
          child: const Icon(Icons.edit_outlined),
        ),
        body: RefreshIndicator(
          color: TronColors.primary,
          onRefresh: _load,
          child: _loading && _topics.isEmpty
              ? const Center(
                  child: CircularProgressIndicator(color: TronColors.primary),
                )
              : _topics.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 48),
                        TronEmptyView(
                          message: '暂无讨论帖子，来发第一条吧',
                          icon: Icons.forum_outlined,
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _topics.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final t = _topics[index];
                        return TronCard(
                          onTap: () => Get.to(
                            () => ForumTopicDetailPage(
                              api: widget.api,
                              topic: t,
                            ),
                          )?.then((_) => _load()),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: TronTheme.titleColor(context),
                                ),
                              ),
                              if (t.content.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  TronFormat.stripHtml(t.content),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: TronTheme.subtitleColor(context),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    [
                                      if (t.authorName.isNotEmpty) t.authorName,
                                      TronFormat.date(t.createdAt),
                                    ].where((e) => e.isNotEmpty).join(' · '),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: TronTheme.infoColor(context),
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    Icons.thumb_up_outlined,
                                    size: 14,
                                    color: TronTheme.infoColor(context),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${t.likeCount}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: TronTheme.infoColor(context),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Icon(
                                    Icons.chat_bubble_outline,
                                    size: 14,
                                    color: TronTheme.infoColor(context),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${t.replyCount}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: TronTheme.infoColor(context),
                                    ),
                                  ),
                                ],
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

class ForumTopicDetailPage extends StatefulWidget {
  const ForumTopicDetailPage({
    super.key,
    required this.api,
    required this.topic,
  });

  final TronFullApiService api;
  final TronTopic topic;

  @override
  State<ForumTopicDetailPage> createState() => _ForumTopicDetailPageState();
}

class _ForumTopicDetailPageState extends State<ForumTopicDetailPage> {
  late TronTopic _topic;
  final _replyCtrl = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _topic = widget.topic;
    _load();
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final detail = await widget.api.getTopicDetail(widget.topic.id);
      if (mounted) setState(() => _topic = detail);
    } catch (_) {}
  }

  Future<void> _sendReply() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      final ok = await widget.api.replyTopic(
        topicId: _topic.id,
        content: text,
      );
      if (ok) {
        _replyCtrl.clear();
        toastSuccess0('回复成功');
        await _load();
      } else {
        toastFailure0('回复失败');
      }
    } catch (e) {
      toastFailure0('回复失败：$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _topic;
    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('讨论详情'),
          actions: [
            IconButton(
              icon: Icon(
                t.liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                color: t.liked ? TronColors.primary : null,
              ),
              onPressed: () async {
                await widget.api.likeTopic(t.id);
                await _load();
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TronCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: TronTheme.titleColor(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [
                            if (t.authorName.isNotEmpty) t.authorName,
                            TronFormat.dateTime(t.createdAt),
                          ].where((e) => e.isNotEmpty).join(' · '),
                          style: TextStyle(
                            fontSize: 12,
                            color: TronTheme.infoColor(context),
                          ),
                        ),
                        const Divider(height: 20),
                        TronHtmlText(html: t.content),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TronSectionHeader(title: '回复（${t.replies.length}）'),
                  const SizedBox(height: 10),
                  if (t.replies.isEmpty)
                    const TronCard(
                      child: Center(
                        child: Text(
                          '暂无回复',
                          style: TextStyle(color: TronColors.info),
                        ),
                      ),
                    )
                  else
                    ...t.replies.map(
                      (r) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TronCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    r.authorName.isNotEmpty ? r.authorName : '同学',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: TronTheme.titleColor(context),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    TronFormat.dateTime(r.createdAt),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: TronTheme.infoColor(context),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              TronHtmlText(html: r.content, fontSize: 13),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              child: Container(
                color: TronTheme.cardColor(context),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _replyCtrl,
                        decoration: InputDecoration(
                          hintText: '写下你的回复…',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _sending ? null : _sendReply,
                      style: FilledButton.styleFrom(
                        backgroundColor: TronColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(_sending ? '发送中' : '发送'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
