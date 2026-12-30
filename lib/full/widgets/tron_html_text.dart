import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:url_launcher/url_launcher.dart';

/// 轻量安全的日期格式化与 HTML 文本渲染工具（避免引入额外依赖）。
class TronFormat {
  TronFormat._();

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static String date(DateTime? dt) {
    if (dt == null) return '';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  static String dateTime(DateTime? dt) {
    if (dt == null) return '';
    return '${date(dt)} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  static String relativeDeadline(DateTime? dt) {
    if (dt == null) return '无截止时间';
    final now = DateTime.now();
    final diff = dt.difference(now);
    if (diff.isNegative) {
      return '已截止 · ${dateTime(dt)}';
    }
    if (diff.inHours < 1) {
      return '${diff.inMinutes.clamp(1, 59)} 分钟后截止';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} 小时后截止';
    }
    if (diff.inDays < 7) {
      return '${diff.inDays} 天后截止 · ${dateTime(dt)}';
    }
    return dateTime(dt);
  }

  static Color deadlineColor(DateTime? dt) {
    if (dt == null) return TronColors.info;
    final diff = dt.difference(DateTime.now());
    if (diff.isNegative) return TronColors.danger;
    if (diff.inHours < 24) return TronColors.danger;
    if (diff.inDays < 3) return TronColors.warning;
    return TronColors.success;
  }

  static String stripHtml(String raw) {
    if (raw.isEmpty) return '';
    if (!raw.contains('<')) return raw.trim();
    final doc = html_parser.parse(raw);
    return (doc.body?.text ?? raw).replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}

/// 将服务端返回的 HTML 富文本解析为清爽的原生可选择文本（支持外链点击提示）。
class TronHtmlText extends StatelessWidget {
  const TronHtmlText({
    super.key,
    required this.html,
    this.maxLines,
    this.fontSize = 14,
  });

  final String html;
  final int? maxLines;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final text = _toReadableText(html);
    if (text.isEmpty) {
      return Text(
        '暂无详细内容',
        style: TextStyle(fontSize: fontSize, color: TronTheme.infoColor(context)),
      );
    }

    final style = TextStyle(
      fontSize: fontSize,
      height: 1.55,
      color: TronTheme.subtitleColor(context),
    );

    if (maxLines != null) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    final links = _extractLinks(html);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(text, style: style),
        if (links.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: links
                .map(
                  (link) => ActionChip(
                    avatar: const Icon(
                      Icons.link,
                      size: 16,
                      color: TronColors.primary,
                    ),
                    label: Text(
                      link.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () async {
                      final uri = Uri.tryParse(link.href);
                      if (uri != null && await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  String _toReadableText(String raw) {
    if (raw.isEmpty) return '';
    if (!raw.contains('<')) return raw.trim();
    final withBreaks = raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'</li\s*>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ');
    final doc = html_parser.parse(withBreaks);
    return (doc.body?.text ?? raw).replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  List<({String label, String href})> _extractLinks(String raw) {
    if (!raw.contains('<a')) return const [];
    final doc = html_parser.parse(raw);
    final result = <({String label, String href})>[];
    for (final a in doc.querySelectorAll('a[href]')) {
      final href = (a.attributes['href'] ?? '').trim();
      if (!href.startsWith('http://') && !href.startsWith('https://')) continue;
      final label = a.text.trim().isNotEmpty ? a.text.trim() : href;
      result.add((label: label, href: href));
      if (result.length >= 6) break;
    }
    return result;
  }
}
