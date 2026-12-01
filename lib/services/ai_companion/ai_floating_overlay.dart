import 'dart:async';

import 'package:PiliPlus/services/ai_companion/ai_client.dart';
import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:PiliPlus/services/ai_companion/ai_context_builder.dart';
import 'package:PiliPlus/services/ai_companion/ai_intent_dispatcher.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class AiBubbleMessage {
  final String role; // 'user' | 'assistant'
  final String text;
  final String? badge;

  const AiBubbleMessage({
    required this.role,
    required this.text,
    this.badge,
  });
}

class AiFloatingController {
  AiFloatingController._();
  static final AiFloatingController instance = AiFloatingController._();

  final RxBool expanded = false.obs;
  final RxBool busy = false.obs;
  final RxBool autoCompanion =
      AiCompanionStorage.loadConfig().autoDanmakuCompanion.obs;
  final RxList<AiBubbleMessage> messages = <AiBubbleMessage>[].obs;

  Timer? _autoTimer;
  String _lastHighlightSig = '';

  void openPanel() {
    expanded.value = true;
  }

  void togglePanel() {
    expanded.value = !expanded.value;
  }

  void setAutoCompanion(bool value) {
    autoCompanion.value = value;
    final cfg = AiCompanionStorage.loadConfig().copyWith(
      autoDanmakuCompanion: value,
    );
    AiCompanionStorage.saveConfig(cfg);
    if (value) {
      _startAutoTimer();
    } else {
      _stopAutoTimer();
    }
  }

  void syncAutoTimer() {
    if (autoCompanion.value) {
      _startAutoTimer();
    } else {
      _stopAutoTimer();
    }
  }

  void _startAutoTimer() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _runAutoDanmakuTick(),
    );
  }

  void _stopAutoTimer() {
    _autoTimer?.cancel();
    _autoTimer = null;
  }

  Future<void> _runAutoDanmakuTick() async {
    if (busy.value) return;
    final cfg = AiCompanionStorage.loadConfig();
    if (!cfg.enabled || !cfg.isReady || !autoCompanion.value) return;
    final page = AiPageContextTracker.current.value;
    if (page == null || page.kind != AiPageKind.live) return;

    final rawDm = page.recentDanmakuProvider?.call() ?? const <String>[];
    if (rawDm.length < 6) return;

    try {
      final summaryRes = await AiCompanionClient.summarizeDanmaku(
        config: cfg,
        recentDanmaku: rawDm,
      );
      if (!summaryRes.isHighlight || summaryRes.summary.isEmpty) return;
      if (summaryRes.summary == _lastHighlightSig) return;
      _lastHighlightSig = summaryRes.summary;

      busy.value = true;
      final sysPrompt = await AiContextBuilder.buildSystemPrompt(
        config: cfg,
        danmakuSummaryOverride: summaryRes.summary,
      );
      final res = await AiCompanionClient.chatCompletion(
        config: cfg,
        systemPrompt: sysPrompt,
        history: _recentHistory(),
        userPrompt: '直播间刚刚出现高能弹幕，请你自然地主动吐槽或搭一句话（不超过2句）。',
      );
      messages.add(
        AiBubbleMessage(
          role: 'assistant',
          text: res.reply,
          badge: res.usedFallback ? '高能陪看 · 兜底' : '高能陪看',
        ),
      );
    } catch (_) {
    } finally {
      busy.value = false;
    }
  }

  List<AiTurn> _recentHistory() {
    return messages
        .map((m) => AiTurn(role: m.role, content: m.text))
        .toList();
  }

  Future<void> sendText(String input) async {
    final text = input.trim();
    if (text.isEmpty || busy.value) return;
    final cfg = AiCompanionStorage.loadConfig();
    if (!cfg.isReady) {
      SmartDialog.showToast('请先在「设置 - AI 助手与搭子」填写 API Key');
      Get.toNamed('/aiSetting');
      return;
    }

    final history = _recentHistory();
    messages.add(AiBubbleMessage(role: 'user', text: text));
    busy.value = true;
    try {
      final sysPrompt = await AiContextBuilder.buildSystemPrompt(config: cfg);
      final res = await AiCompanionClient.chatCompletion(
        config: cfg,
        systemPrompt: sysPrompt,
        history: history,
        userPrompt: text,
      );
      final actionNote = await AiIntentDispatcher.dispatch(res);
      final badgeParts = <String>[
        if (actionNote != null) actionNote,
        if (res.usedFallback) '已切兜底',
      ];
      messages.add(
        AiBubbleMessage(
          role: 'assistant',
          text: res.reply,
          badge: badgeParts.isEmpty ? null : badgeParts.join(' · '),
        ),
      );
    } catch (e) {
      messages.add(AiBubbleMessage(role: 'assistant', text: '请求失败：$e'));
    } finally {
      busy.value = false;
    }
  }

  Future<void> lookAtFrame() async {
    if (busy.value) return;
    final cfg = AiCompanionStorage.loadConfig();
    if (!cfg.isReady) {
      SmartDialog.showToast('请先在「设置 - AI 助手与搭子」填写 API Key');
      Get.toNamed('/aiSetting');
      return;
    }
    final page = AiPageContextTracker.current.value;
    if (page?.captureFrame == null) {
      SmartDialog.showToast('请在视频或直播播放页使用「看一眼画面」');
      return;
    }

    busy.value = true;
    messages.add(const AiBubbleMessage(role: 'user', text: '看一眼当前画面'));
    try {
      final bytes = await page!.captureFrame!.call();
      if (bytes == null || bytes.isEmpty) {
        messages.add(
          const AiBubbleMessage(
            role: 'assistant',
            text: '当前播放器内核暂未返回画面帧（Media3 纹理模式暂不支持直接截帧，切回 mpv 或纯文字提问即可）。',
          ),
        );
        return;
      }
      final sysPrompt = await AiContextBuilder.buildSystemPrompt(
        config: cfg,
        includeJsonProtocol: false,
      );
      final res = await AiCompanionClient.visionCompletion(
        config: cfg,
        imageBytes: bytes,
        prompt: '看一眼当前播放器画面，结合上下文和弹幕自然地吐槽或点评 2-3 句。',
        systemPrompt: sysPrompt,
      );
      messages.add(
        AiBubbleMessage(
          role: 'assistant',
          text: res.reply,
          badge: '视觉识图',
        ),
      );
    } catch (e) {
      messages.add(AiBubbleMessage(role: 'assistant', text: '识图失败：$e'));
    } finally {
      busy.value = false;
    }
  }
}

class AiCompanionOverlay extends StatefulWidget {
  final Widget child;

  const AiCompanionOverlay({super.key, required this.child});

  @override
  State<AiCompanionOverlay> createState() => _AiCompanionOverlayState();
}

class _AiCompanionOverlayState extends State<AiCompanionOverlay> {
  double _dx = 12;
  double _dy = 220;
  bool _initializedPos = false;
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    AiFloatingController.instance.syncAutoTimer();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollBottom() {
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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.viewPaddingOf(context);
    if (!_initializedPos && size.width > 0) {
      _dx = size.width - 58;
      _dy = (size.height * 0.62).clamp(pad.top + 60, size.height - pad.bottom - 120);
      _initializedPos = true;
    }

    return Stack(
      children: [
        widget.child,
        Obx(() {
          final cfg = AiCompanionStorage.configNotifier.value;
          if (!cfg.enabled || !cfg.showFloatingBall) {
            return const SizedBox.shrink();
          }
          final ctrl = AiFloatingController.instance;
          final isExpanded = ctrl.expanded.value;
          final clampedX = _dx.clamp(6.0, (size.width - 52).clamp(6.0, 2000.0));
          final clampedY =
              _dy.clamp(pad.top + 12, (size.height - pad.bottom - 64).clamp(60.0, 2000.0));

          return Stack(
            children: [
              if (isExpanded)
                Positioned(
                  right: 12,
                  bottom: MediaQuery.viewInsetsOf(context).bottom + pad.bottom + 76,
                  child: _buildPanel(context, size),
                ),
              Positioned(
                left: clampedX,
                top: clampedY,
                child: GestureDetector(
                  onPanUpdate: (d) {
                    setState(() {
                      _dx = (_dx + d.delta.dx).clamp(6.0, size.width - 52);
                      _dy = (_dy + d.delta.dy)
                          .clamp(pad.top + 12, size.height - pad.bottom - 64);
                    });
                  },
                  onTap: ctrl.togglePanel,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xCC1B1F2A),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isExpanded
                              ? const Color(0xFF60A5FA)
                              : const Color(0x55FFFFFF),
                          width: 1.2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x44000000),
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Center(
                        child: ctrl.busy.value
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                isExpanded
                                    ? Icons.close_rounded
                                    : Icons.auto_awesome_rounded,
                                size: 20,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildPanel(BuildContext context, Size screenSize) {
    final ctrl = AiFloatingController.instance;
    final panelW = (screenSize.width - 24).clamp(280.0, 360.0);
    final panelH = (screenSize.height * 0.44).clamp(260.0, 420.0);

    return Material(
      color: Colors.transparent,
      child: Container(
        width: panelW,
        height: panelH,
        decoration: BoxDecoration(
          color: const Color(0xD9161922),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x33FFFFFF)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: Color(0xFF93C5FD),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Obx(() {
                      final page = AiPageContextTracker.current.value;
                      final label = page == null
                          ? 'AI 陪看搭子'
                          : (page.kind == AiPageKind.live
                              ? 'AI 搭子 · 直播中'
                              : 'AI 搭子 · 看视频');
                      return Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    }),
                  ),
                  IconButton(
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                    tooltip: '清空',
                    color: Colors.white70,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => ctrl.messages.clear(),
                  ),
                  IconButton(
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                    tooltip: 'AI 设置',
                    color: Colors.white70,
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () {
                      ctrl.expanded.value = false;
                      Get.toNamed('/aiSetting');
                    },
                  ),
                  IconButton(
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                    tooltip: '收起',
                    color: Colors.white70,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    onPressed: () => ctrl.expanded.value = false,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      await ctrl.lookAtFrame();
                      _scrollBottom();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x3360A5FA),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0x6660A5FA)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.visibility_outlined,
                              size: 14, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            '看一眼画面',
                            style: TextStyle(color: Colors.white, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    '自动弹幕陪看',
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    height: 24,
                    child: Obx(
                      () => Switch(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        value: ctrl.autoCompanion.value,
                        onChanged: ctrl.setAutoCompanion,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 8, color: Color(0x22FFFFFF)),
            Expanded(
              child: Obx(() {
                final list = ctrl.messages;
                if (list.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        '试试对我说：\n“帮我找一下某某的直播间”\n“搜一下某某视频”或点上方「看一眼画面」',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ),
                  );
                }
                _scrollBottom();
                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  itemCount: list.length,
                  itemBuilder: (ctx, i) {
                    final m = list[i];
                    final isUser = m.role == 'user';
                    return Align(
                      alignment:
                          isUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: GestureDetector(
                        onLongPress: () {
                          Clipboard.setData(ClipboardData(text: m.text));
                          SmartDialog.showToast('已复制');
                        },
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          constraints: BoxConstraints(maxWidth: panelW * 0.82),
                          decoration: BoxDecoration(
                            color: isUser
                                ? const Color(0xCC2563EB)
                                : const Color(0xCC2A2F3D),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (m.badge != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Text(
                                    m.badge!,
                                    style: const TextStyle(
                                      color: Color(0xFF93C5FD),
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              Text(
                                m.text,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: const Color(0x33FFFFFF),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: TextField(
                        controller: _inputCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        cursorColor: Colors.white,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (val) async {
                          _inputCtrl.clear();
                          await ctrl.sendText(val);
                        },
                        decoration: const InputDecoration(
                          hintText: '聊聊天或下指令...',
                          hintStyle: TextStyle(color: Colors.white54, fontSize: 12.5),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Obx(
                    () => IconButton(
                      iconSize: 20,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      color: const Color(0xFF60A5FA),
                      onPressed: ctrl.busy.value
                          ? null
                          : () async {
                              final t = _inputCtrl.text;
                              _inputCtrl.clear();
                              await ctrl.sendText(t);
                            },
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
