import 'dart:convert';

import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/models/dynamics/result.dart';
import 'package:PiliPlus/services/ai_companion/ai_client.dart';
import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class DynamicAiTranslateBar extends StatefulWidget {
  static final RegExp _emojiTokenRe = RegExp(r'\[[^\]]+\]');
  static final RegExp _urlRe = RegExp(r'https?://\S+');
  static final RegExp _foreignRe = RegExp(r'[\u3040-\u30FF\uAC00-\uD7AF]|[A-Za-z]{4,}');
  static final RegExp _cjkRe = RegExp(r'[\u4E00-\u9FFF]');
  static final RegExp _jpKrRe = RegExp(r'[\u3040-\u30FF\uAC00-\uD7AF]');
  static final RegExp _latinRe = RegExp(r'[A-Za-z]');
  static final RegExp _replyPrefixRe = RegExp(r'^回复\s*@[^\s:：]+[:：]?\s*');
  static final RegExp _fenceStartRe = RegExp(r'^```[a-zA-Z]*\s*');
  static final RegExp _fenceEndRe = RegExp(r'\s*```$');
  final DynamicItemModel item;
  final bool isDetail;

  const DynamicAiTranslateBar({
    super.key,
    required this.item,
    this.isDetail = false,
  });

  static String extractDynamicText(DynamicItemModel item) {
    final buf = StringBuffer();
    final mainMod = item.modules.moduleDynamic;
    final mainDesc =
        mainMod?.desc?.text ?? mainMod?.major?.opus?.summary?.text ?? '';
    if (mainDesc.trim().isNotEmpty) {
      buf.writeln(mainDesc.trim());
    }
    final orig = item.orig;
    if (orig != null) {
      final origMod = orig.modules.moduleDynamic;
      final origDesc =
          origMod?.desc?.text ?? origMod?.major?.opus?.summary?.text ?? '';
      if (origDesc.trim().isNotEmpty) {
        final origAuthor = orig.modules.moduleAuthor?.name ?? '原动态';
        buf.writeln('[转发 $origAuthor] ${origDesc.trim()}');
      }
    }
    return buf.toString().trim();
  }

  static Map<String, ({String url, double size})> extractEmojiMap(
    DynamicItemModel item,
  ) {
    final map = <String, ({String url, double size})>{};
    void collect(List<RichTextNodeItem>? nodes) {
      if (nodes == null) return;
      for (final n in nodes) {
        if (n.type == 'RICH_TEXT_NODE_TYPE_EMOJI' && n.emoji != null) {
          final key = (n.origText ?? n.text ?? '').trim();
          final url = n.emoji!.url;
          if (key.isNotEmpty && url != null && url.isNotEmpty) {
            map[key] = (url: url, size: (n.emoji!.size).toDouble());
          }
        }
      }
    }

    final mainMod = item.modules.moduleDynamic;
    collect(mainMod?.desc?.richTextNodes);
    collect(mainMod?.major?.opus?.summary?.richTextNodes);
    final origMod = item.orig?.modules.moduleDynamic;
    collect(origMod?.desc?.richTextNodes);
    collect(origMod?.major?.opus?.summary?.richTextNodes);
    return map;
  }

  static bool shouldShowForText(String text, {bool isDetail = false}) {
    if (text.isEmpty) return false;
    if (isDetail) return true;
    final cleaned = text
        .replaceFirst(_replyPrefixRe, '')
        .replaceAll(_emojiTokenRe, ' ')
        .replaceAll(_urlRe, ' ');
    if (_jpKrRe.hasMatch(cleaned)) return true;
    if (!_foreignRe.hasMatch(cleaned)) return false;
    final cjkCount = _cjkRe.allMatches(cleaned).length;
    final latinCount = _latinRe.allMatches(cleaned).length;
    return cjkCount == 0 || latinCount > cjkCount * 2;
  }

  static String cleanTranslation(String raw) {
    var s = raw.trim();
    if (s.startsWith('```')) {
      s = s
          .replaceFirst(_fenceStartRe, '')
          .replaceFirst(_fenceEndRe, '')
          .trim();
    }
    if (s.startsWith('{') && s.endsWith('}')) {
      try {
        final decoded = jsonDecode(s);
        if (decoded is Map && decoded.isNotEmpty) {
          final v = decoded['reply'] ??
              decoded['翻译'] ??
              decoded['翻译结果'] ??
              decoded['translation'] ??
              decoded.values.first;
          if (v != null) {
            s = v.toString().trim();
          }
        }
      } catch (_) {}
    }
    return s.replaceAll('\\n', '\n').trim();
  }

  @override
  State<DynamicAiTranslateBar> createState() =>
      _DynamicAiTranslateBarState();
}

class _DynamicAiTranslateBarState extends State<DynamicAiTranslateBar> {
  static final Map<String, String> _cache = {};
  bool _loading = false;
  bool _expanded = true;

  String get _cacheKey =>
      (widget.item.idStr ?? widget.item.hashCode).toString();

  Future<void> _translate(String text) async {
    if (_loading) return;
    final cfg = AiCompanionStorage.loadConfig();
    if (!cfg.isReady) {
      SmartDialog.showToast('请先在「设置 - AI 助手与搭子」填写 API Key');
      Get.toNamed('/aiSetting');
      return;
    }
    setState(() {
      _loading = true;
      _expanded = true;
    });
    try {
      final res = await AiCompanionClient.chatCompletion(
        config: cfg,
        systemPrompt:
            '你是二次元与多语言翻译助手。请将用户提供的 B 站动态原文准确自然地翻译为简体中文，保留原样 [表情名] 占位符不要改动；如有圈内梗可极简括注。请严格输出 JSON：{"reply":"译文内容","action":"none","mood":"idle"}。',
        history: const [],
        userPrompt: '请翻译以下动态内容：\n$text',
        cancelPrevious: false,
      );
      if (_cache.length >= 100) _cache.remove(_cache.keys.first);
      _cache[_cacheKey] =
          DynamicAiTranslateBar.cleanTranslation(res.reply);
    } catch (e) {
      SmartDialog.showToast('翻译失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<InlineSpan> _buildRichSpans(
    String translated,
    Map<String, ({String url, double size})> emojis,
    TextStyle? baseStyle,
  ) {
    if (emojis.isEmpty) {
      return [TextSpan(text: translated, style: baseStyle)];
    }
    final spans = <InlineSpan>[];
    final re = DynamicAiTranslateBar._emojiTokenRe;
    int last = 0;
    for (final m in re.allMatches(translated)) {
      if (m.start > last) {
        spans.add(
          TextSpan(
            text: translated.substring(last, m.start),
            style: baseStyle,
          ),
        );
      }
      final token = m.group(0)!;
      final emoji = emojis[token];
      if (emoji != null) {
        final px = (emoji.size * 20.0).clamp(18.0, 40.0);
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: NetworkImgLayer(
                src: emoji.url,
                type: .emote,
                width: px,
                height: px,
              ),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: token, style: baseStyle));
      }
      last = m.end;
    }
    if (last < translated.length) {
      spans.add(
        TextSpan(
          text: translated.substring(last),
          style: baseStyle,
        ),
      );
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final text = DynamicAiTranslateBar.extractDynamicText(widget.item);
    if (!DynamicAiTranslateBar.shouldShowForText(
      text,
      isDetail: widget.isDetail,
    )) {
      return const SizedBox.shrink();
    }
    final cached = _cache[_cacheKey];
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  if (cached != null) {
                    setState(() => _expanded = !_expanded);
                  } else {
                    _translate(text);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_loading)
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.6,
                            color: theme.colorScheme.primary,
                          ),
                        )
                      else
                        Icon(
                          Icons.translate_rounded,
                          size: 13,
                          color: theme.colorScheme.primary,
                        ),
                      const SizedBox(width: 4),
                      Text(
                        _loading
                            ? '翻译中...'
                            : (cached == null
                                ? 'AI 翻译'
                                : (_expanded ? '收起译文' : '展开译文')),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (cached != null && _expanded) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => Utils.copyText(cached),
                  child: Text(
                    '复制译文',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (cached != null && _expanded)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color:
                      theme.colorScheme.outline.withValues(alpha: 0.16),
                ),
              ),
              child: SelectableText.rich(
                TextSpan(
                  children: _buildRichSpans(
                    cached,
                    DynamicAiTranslateBar.extractEmojiMap(widget.item),
                    theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
