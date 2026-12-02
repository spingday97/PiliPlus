import 'package:PiliPlus/models/dynamics/result.dart';
import 'package:PiliPlus/services/ai_companion/ai_client.dart';
import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class DynamicAiTranslateBar extends StatefulWidget {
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
    final mainDesc = mainMod?.desc?.text ?? mainMod?.major?.opus?.summary?.text ?? '';
    if (mainDesc.trim().isNotEmpty) {
      buf.writeln(mainDesc.trim());
    }
    final orig = item.orig;
    if (orig != null) {
      final origMod = orig.modules.moduleDynamic;
      final origDesc = origMod?.desc?.text ?? origMod?.major?.opus?.summary?.text ?? '';
      if (origDesc.trim().isNotEmpty) {
        final origAuthor = orig.modules.moduleAuthor?.name ?? '原动态';
        buf.writeln('[转发 $origAuthor] ${origDesc.trim()}');
      }
    }
    return buf.toString().trim();
  }

  static bool shouldShowForText(String text, {bool isDetail = false}) {
    if (text.isEmpty) return false;
    if (isDetail) return true;
    // Show on feed cards when containing Japanese kana, Hangul, or 4+ letter English words
    return RegExp(r'[\u3040-\u30FF\uAC00-\uD7AF]|[A-Za-z]{4,}').hasMatch(text);
  }

  @override
  State<DynamicAiTranslateBar> createState() => _DynamicAiTranslateBarState();
}

class _DynamicAiTranslateBarState extends State<DynamicAiTranslateBar> {
  static final Map<String, String> _cache = {};
  bool _loading = false;
  bool _expanded = true;

  String get _cacheKey => (widget.item.idStr ?? widget.item.hashCode).toString();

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
        systemPrompt: '你是一位精通二次元、VTuber 与多国语言的翻译助手。请将用户提供的 B 站动态原文准确、自然地翻译为简体中文；如有常见圈内梗或专有名词可极简括注，不要输出多余寒暄或 JSON。',
        history: const [],
        userPrompt: '请翻译以下动态内容：\n$text',
      );
      _cache[_cacheKey] = res.reply.trim();
    } catch (e) {
      SmartDialog.showToast('翻译失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = DynamicAiTranslateBar.extractDynamicText(widget.item);
    if (!DynamicAiTranslateBar.shouldShowForText(text, isDetail: widget.isDetail)) {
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
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.colorScheme.outline.withValues(alpha: 0.16),
                ),
              ),
              child: SelectableText(
                cached,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
              ),
            ),
        ],
      ),
    );
  }
}
