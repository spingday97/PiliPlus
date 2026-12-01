import 'dart:async';
import 'dart:typed_data';

import 'package:PiliPlus/services/ai/ai_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

class AiQuickAction {
  final String label;
  final String prompt;
  final bool attachFrame;

  const AiQuickAction({
    required this.label,
    required this.prompt,
    this.attachFrame = false,
  });
}

Future<void> showAiChatSheet({
  required BuildContext context,
  required String title,
  required Future<String> Function() contextBuilder,
  required List<AiQuickAction> quickActions,
  Future<Uint8List?> Function()? captureFrame,
  String? defaultPersonaId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: 0.78,
      child: _AiChatSheetBody(
        title: title,
        contextBuilder: contextBuilder,
        quickActions: quickActions,
        captureFrame: captureFrame,
        defaultPersonaId: defaultPersonaId,
      ),
    ),
  );
}

class _AiChatSheetBody extends StatefulWidget {
  final String title;
  final Future<String> Function() contextBuilder;
  final List<AiQuickAction> quickActions;
  final Future<Uint8List?> Function()? captureFrame;
  final String? defaultPersonaId;

  const _AiChatSheetBody({
    required this.title,
    required this.contextBuilder,
    required this.quickActions,
    this.captureFrame,
    this.defaultPersonaId,
  });

  @override
  State<_AiChatSheetBody> createState() => _AiChatSheetBodyState();
}

class _AiChatSheetBodyState extends State<_AiChatSheetBody> {
  late AiConfig _config;
  late AiTokenUsage _usage;
  late String _selectedPersonaId;

  final List<AiChatMessage> _messages = [];
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _sending = false;
  bool _includeFrame = false;
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _config = AiStorage.loadConfig();
    _usage = AiStorage.loadUsage();
    _selectedPersonaId = _resolveInitialPersona();
  }

  String _resolveInitialPersona() {
    if (widget.defaultPersonaId != null &&
        _config.personas.any((e) => e.id == widget.defaultPersonaId)) {
      return widget.defaultPersonaId!;
    }
    return _config.activePersona.id;
  }

  AiPersona get _currentPersona => _config.personas.firstWhere(
        (e) => e.id == _selectedPersonaId,
        orElse: () => _config.activePersona,
      );

  @override
  void dispose() {
    _sub?.cancel();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String text, {bool forceFrame = false}) async {
    final prompt = text.trim();
    if (prompt.isEmpty || _sending) return;

    _config = AiStorage.loadConfig();
    _usage = AiStorage.loadUsage();
    if (!_config.enabled) {
      SmartDialog.showToast('AI 助手已关闭，请先在设置中开启');
      return;
    }
    if (!_config.isConfigured) {
      SmartDialog.showToast('请先在设置中填写 API Key 和模型');
      Get.toNamed('/aiSetting');
      return;
    }
    if (_usage.todayTotal >= _config.dailyTokenLimit) {
      SmartDialog.showToast(
        '提示：今日已用 ${_usage.todayTotal} tokens，已达软上限',
      );
    }

    final wantFrame = (forceFrame || _includeFrame) && widget.captureFrame != null;
    final historySnapshot = List<AiChatMessage>.from(_messages);

    setState(() {
      _sending = true;
      _inputCtrl.clear();
      _messages.add(AiChatMessage(role: 'user', content: prompt, hasImage: wantFrame));
      _messages.add(AiChatMessage(role: 'assistant', content: ''));
    });
    _scrollToBottom();

    try {
      final ctxText = await widget.contextBuilder();
      Uint8List? frameBytes;
      if (wantFrame) {
        try {
          frameBytes = await widget.captureFrame?.call();
        } catch (_) {}
      }

      final assistantIdx = _messages.length - 1;
      final buf = StringBuffer();
      final stream = AiClient.streamReply(
        config: _config,
        history: historySnapshot,
        userPrompt: prompt,
        ephemeralContext: ctxText,
        imageBytes: frameBytes,
        personaOverride: _currentPersona,
      );

      final completer = Completer<void>();
      _sub = stream.listen(
        (chunk) {
          buf.write(chunk);
          if (mounted) {
            setState(() {
              _messages[assistantIdx] =
                  _messages[assistantIdx].copyWith(content: buf.toString());
            });
            _scrollToBottom();
          }
        },
        onError: (Object err) {
          if (mounted) {
            setState(() {
              _messages[assistantIdx] = _messages[assistantIdx].copyWith(
                content: '请求失败：$err',
              );
            });
          }
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete();
        },
        cancelOnError: true,
      );

      await completer.future;
    } catch (e) {
      if (mounted && _messages.isNotEmpty) {
        setState(() {
          _messages[_messages.length - 1] = _messages.last.copyWith(
            content: '请求异常：$e',
          );
        });
      }
    } finally {
      _sub = null;
      if (mounted) {
        setState(() {
          _sending = false;
          _usage = AiStorage.loadUsage();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome_outlined, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${_currentPersona.name} · 今日 ${_usage.todayTotal} tokens',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: '切换人设',
                  icon: const Icon(Icons.face_retouching_natural_outlined, size: 20),
                  onSelected: (id) => setState(() => _selectedPersonaId = id),
                  itemBuilder: (ctx) => _config.personas
                      .map(
                        (p) => PopupMenuItem<String>(
                          value: p.id,
                          child: Row(
                            children: [
                              if (p.id == _selectedPersonaId)
                                const Icon(Icons.check, size: 16)
                              else
                                const SizedBox(width: 16),
                              const SizedBox(width: 8),
                              Text(p.name),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
                IconButton(
                  tooltip: '清空对话',
                  icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                  onPressed: _sending
                      ? null
                      : () => setState(() => _messages.clear()),
                ),
                IconButton(
                  tooltip: 'AI 设置',
                  icon: const Icon(Icons.settings_outlined, size: 20),
                  onPressed: () async {
                    await Get.toNamed('/aiSetting');
                    if (mounted) {
                      setState(() {
                        _config = AiStorage.loadConfig();
                        _usage = AiStorage.loadUsage();
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          if (widget.quickActions.isNotEmpty)
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: widget.quickActions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (ctx, idx) {
                  final act = widget.quickActions[idx];
                  return ActionChip(
                    label: Text(act.label, style: const TextStyle(fontSize: 12)),
                    onPressed: _sending
                        ? null
                        : () => _send(act.prompt, forceFrame: act.attachFrame),
                  );
                },
              ),
            ),
          const Divider(height: 12),
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _config.isConfigured
                            ? '点上方快捷指令，或直接输入问题。\n平时零后台请求，用完即弃上下文以节省 Token。'
                            : '尚未配置 API Key，点右上角设置图标即可填入 DeepSeek 或 Gemini。',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    itemCount: _messages.length,
                    itemBuilder: (ctx, idx) {
                      final msg = _messages[idx];
                      final isUser = msg.role == 'user';
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: GestureDetector(
                          onLongPress: msg.content.isEmpty
                              ? null
                              : () {
                                  Clipboard.setData(
                                    ClipboardData(text: msg.content),
                                  );
                                  SmartDialog.showToast('已复制内容');
                                },
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 5),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * 0.82,
                            ),
                            decoration: BoxDecoration(
                              color: isUser
                                  ? theme.colorScheme.primaryContainer
                                  : theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              msg.content.isEmpty && _sending
                                  ? '思考中...'
                                  : (msg.hasImage && isUser
                                      ? '[已附当前画面] ${msg.content}'
                                      : msg.content),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            child: Row(
              children: [
                if (widget.captureFrame != null)
                  IconButton(
                    tooltip: _includeFrame ? '已开启附带画面' : '附带当前画面截帧',
                    icon: Icon(
                      _includeFrame
                          ? Icons.image
                          : Icons.image_outlined,
                      color: _includeFrame ? theme.colorScheme.primary : null,
                    ),
                    onPressed: _sending
                        ? null
                        : () => setState(() => _includeFrame = !_includeFrame),
                  ),
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: '问问 AI 搭子...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  onPressed: _sending ? null : () => _send(_inputCtrl.text),
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
