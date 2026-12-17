import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/services/ai_companion/avatar_theme_manager.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/services/live_media3_player.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/services/ai_companion/ai_client.dart';
import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:PiliPlus/services/ai_companion/ai_context_builder.dart';
import 'package:PiliPlus/services/ai_companion/ai_intent_dispatcher.dart';
import 'package:PiliPlus/services/ai_companion/pet_avatar_widget.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class AiBubbleAction {
  final String label;
  final VoidCallback onTap;

  const AiBubbleAction({required this.label, required this.onTap});
}

class AiBubbleMessage {
  final String role; // 'user' | 'assistant'
  final String text;
  final String? badge;
  final List<AiBubbleAction>? actions;

  const AiBubbleMessage({
    required this.role,
    required this.text,
    this.badge,
    this.actions,
  });
}

class AiFloatingController {
  AiFloatingController._();
  static final AiFloatingController instance = AiFloatingController._();

  final RxBool expanded = false.obs;
  final RxBool busy = false.obs;
  final RxBool isListening = false.obs;
  static const MethodChannel _voiceChannel = MethodChannel('piliplus/voice_recorder');
  final RxBool autoCompanion =
      AiCompanionStorage.loadConfig().autoDanmakuCompanion.obs;
  final RxList<AiBubbleMessage> messages = <AiBubbleMessage>[].obs;

  final Rx<PetMood> mood = PetMood.idle.obs;
  final RxBool isDragging = false.obs;
  final RxnString quickBubble = RxnString();
  final RxnString quickBubbleActionLabel = RxnString();
  Future<void> Function()? _quickBubbleAction;
  final RxBool deepWatchMode = AiCompanionStorage.loadConfig().deepWatchMode.obs;
  final RxBool usePetAvatar = AiCompanionStorage.loadConfig().usePetAvatar.obs;
  Timer? _followLiveTimer;
  double? _duckSavedVolume;
  Set<int>? _knownLiveIds;
  final RxBool lowPowerIdle = false.obs;
  final RxBool peekExpandedInFullscreen = false.obs;

  Timer? _autoTimer;
  Timer? _moodRevertTimer;
  Timer? _bubbleTimer;
  Timer? _inactivityTimer;
  Timer? _peekReturnTimer;
  String _lastHighlightSig = '';

  static final Random _rng = Random();
  static const List<String> _doubleTapLines = [
    '嘿嘿，别戳啦~',
    '好痒好痒！再戳要收费咯！',
    '今天也一起开心看播呀~',
    '抓到一只爱摸鱼的你！',
    '哼哼，本搭子随时在线！',
  ];

  void schedulePeekReturn() {
    _peekReturnTimer?.cancel();
    _peekReturnTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!expanded.value && !isDragging.value && quickBubble.value == null) {
        peekExpandedInFullscreen.value = false;
      }
    });
  }

  void wakeFromPeek({bool autoReturn = false}) {
    _peekReturnTimer?.cancel();
    peekExpandedInFullscreen.value = true;
    touchInteraction();
    if (autoReturn) schedulePeekReturn();
  }

  void touchInteraction() {
    lowPowerIdle.value = false;
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(const Duration(seconds: 30), () {
      if (!expanded.value && !isDragging.value && !busy.value) {
        lowPowerIdle.value = true;
        peekExpandedInFullscreen.value = false;
      }
    });
  }

  void triggerMoodByName(String name) => triggerMood(PetMood.fromString(name));

  void triggerMood(PetMood nextMood) {
    if (isDragging.value) return;
    _moodRevertTimer?.cancel();
    mood.value = nextMood;
    if (nextMood == PetMood.laugh ||
        nextMood == PetMood.shock ||
        nextMood == PetMood.smug) {
      _moodRevertTimer = Timer(const Duration(milliseconds: 3500), () {
        if (!isDragging.value) {
          mood.value = PetMood.idle;
        }
      });
    }
  }

  void showQuickBubble(String text, {Duration duration = const Duration(milliseconds: 3500)}) {
    touchInteraction();
    peekExpandedInFullscreen.value = true;
    quickBubble.value = text;
    quickBubbleActionLabel.value = null;
    _quickBubbleAction = null;
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(duration, () {
      quickBubble.value = null;
      quickBubbleActionLabel.value = null;
      _quickBubbleAction = null;
      schedulePeekReturn();
    });
  }

  
void suggestTripleAction(Future<void> Function() onTriple) {
  triggerMood(PetMood.smug);
  touchInteraction();
  peekExpandedInFullscreen.value = true;
  quickBubble.value = '这期含金量拉满了，要不要我帮你一键三连？';
  quickBubbleActionLabel.value = '帮我三连';
  _quickBubbleAction = () async {
    quickBubble.value = null;
    quickBubbleActionLabel.value = null;
    _quickBubbleAction = null;
    try {
      await onTriple();
      triggerMood(PetMood.laugh);
      showQuickBubble('搞定！已经帮你把三连安排妥妥的啦~');
    } catch (e) {
      SmartDialog.showToast('三连失败：$e');
    }
  };
  _bubbleTimer?.cancel();
  _bubbleTimer = Timer(const Duration(seconds: 9), () {
    quickBubble.value = null;
    quickBubbleActionLabel.value = null;
    _quickBubbleAction = null;
    schedulePeekReturn();
  });
}

void triggerLiveBurstRoast(String reason, List<String> recentDm) {
  triggerMood(PetMood.shock);
  if (!expanded.value) showQuickBubble('哇！弹幕刷疯了（$reason），快看发生了什么！', duration: const Duration(seconds: 5));
}

void setUsePetAvatar(bool v) {
  touchInteraction();
  usePetAvatar.value = v;
  AiCompanionStorage.saveConfig(AiCompanionStorage.loadConfig().copyWith(usePetAvatar: v));
  SmartDialog.showToast(v ? '已切换：虚拟宠物形象' : '已切换：极简悬浮球');
}

void suggestSwitchLine(Future<String?> Function() switchFn) {
  triggerMood(PetMood.shock);
  touchInteraction();
  peekExpandedInFullscreen.value = true;
  quickBubble.value = '当前直播线路有点卡顿，要保持原画质切备用节点吗？';
  quickBubbleActionLabel.value = '切备用线';
  _quickBubbleAction = () async {
    quickBubble.value = null;
    quickBubbleActionLabel.value = null;
    _quickBubbleAction = null;
    final msg = await switchFn();
    if (msg != null) {
      triggerMood(PetMood.laugh);
      showQuickBubble(msg);
    } else {
      SmartDialog.showToast('当前没有更多备用线路');
    }
  };
  _bubbleTimer?.cancel();
  _bubbleTimer = Timer(const Duration(seconds: 9), () {
    quickBubble.value = null;
    quickBubbleActionLabel.value = null;
    _quickBubbleAction = null;
    schedulePeekReturn();
  });
}

Future<void> generateReplyInsights() async {
  if (busy.value) return;
  touchInteraction();
  final cfg = AiCompanionStorage.configNotifier.value;
  if (!cfg.isReady) { SmartDialog.showToast('请先填写 API Key'); Get.toNamed('/aiSetting'); return; }
  final page = AiPageContextTracker.current.value;
  if (page == null || page.kind != AiPageKind.video) { SmartDialog.showToast('请在视频页使用热评避坑'); return; }
  busy.value = true;
  messages.add(const AiBubbleMessage(role: 'user', text: '总结评论区神评与避坑勘误'));
  try {
    final sys = await AiContextBuilder.buildSystemPrompt(config: cfg, includeReplies: true);
    final res = await AiCompanionClient.chatCompletion(
      config: cfg, systemPrompt: sys, history: const [],
      userPrompt: '请结合评论区热评，用简洁分点总结大家讨论的核心看点、UP主勘误或避坑提示（不要编造没有的评论）。',
      cancelPrevious: false,
    );
    triggerMood(PetMood.smug);
    messages.add(AiBubbleMessage(role: 'assistant', text: res.reply, badge: '热评避坑总结'));
    _trimMessages();
  } catch (e) {
    messages.add(AiBubbleMessage(role: 'assistant', text: '$e'));
  } finally { busy.value = false; }
}

  void _duckPlayerForVoice() {
    if (_duckSavedVolume != null) return;
    final p = PlPlayerController.instance;
    if (p == null) return;
    final cur = PlPlayerController.getVolumeIfExists() ?? 1.0;
    _duckSavedVolume = cur;
    final target = cur > 0.15 ? 0.15 : cur;
    if (p.useMedia3) {
      LiveMedia3Player.instance.setVolume(target);
    } else {
      PlPlayerController.setVolumeIfExists(target, showIndicator: false);
    }
  }

  void _restorePlayerAfterVoice() {
    final saved = _duckSavedVolume;
    _duckSavedVolume = null;
    if (saved == null) return;
    final p = PlPlayerController.instance;
    if (p == null) return;
    if (p.useMedia3) {
      LiveMedia3Player.instance.setVolume(saved);
    } else {
      PlPlayerController.setVolumeIfExists(saved, showIndicator: false);
    }
  }

  void _trimMessages() {
    if (messages.length > 60) {
      messages.removeRange(0, messages.length - 60);
    }
  }

  void stopFollowLiveMonitor() {
    _followLiveTimer?.cancel();
    _followLiveTimer = null;
  }

void startFollowLiveMonitor() {
  _followLiveTimer?.cancel();
  _followLiveTimer = Timer.periodic(const Duration(seconds: 90), (_) => _checkFollowLiveStart());
  Future.delayed(const Duration(seconds: 6), _checkFollowLiveStart);
}

Future<void> _checkFollowLiveStart() async {
  final cfg = AiCompanionStorage.configNotifier.value;
  if (!cfg.enabled || !cfg.showFloatingBall) return;
  try {
    final res = await LiveHttp.liveFollow(1);
    if (res case Success(:final response)) {
      final list = response.list ?? const [];
      final currentIds = list.map((e) => e.roomid).whereType<int>().toSet();
      if (_knownLiveIds == null) {
        _knownLiveIds = currentIds;
        return;
      }
      final newlyLive = list.where((e) => e.roomid != null && !_knownLiveIds!.contains(e.roomid)).toList();
      _knownLiveIds = currentIds;
      if (newlyLive.isNotEmpty) {
        final item = newlyLive.first;
        final curRoom = AiPageContextTracker.current.value?.roomId;
        if (curRoom != item.roomid.toString()) {
          triggerMood(PetMood.shock);
          touchInteraction();
          peekExpandedInFullscreen.value = true;
          quickBubble.value = '${item.uname ?? "关注主播"} 刚刚开播啦：${item.title ?? ""}';
          quickBubbleActionLabel.value = '立即进房';
          _quickBubbleAction = () async {
            quickBubble.value = null;
            quickBubbleActionLabel.value = null;
            _quickBubbleAction = null;
            PageUtils.toLiveRoom(item.roomid);
          };
          _bubbleTimer?.cancel();
          _bubbleTimer = Timer(const Duration(seconds: 10), () {
            quickBubble.value = null;
            quickBubbleActionLabel.value = null;
            _quickBubbleAction = null;
          });
        }
      }
    }
  } catch (_) {}
}

void setDeepWatchMode(bool v) {
  touchInteraction();
  deepWatchMode.value = v;
  AiCompanionStorage.saveConfig(AiCompanionStorage.loadConfig().copyWith(deepWatchMode: v));
  SmartDialog.showToast(v ? '已切换：深度看片（画面+原声全解析）' : '已切换：极速模式（字幕+弹幕）');
}

Future<void> generateSummaryNotes() async {
  if (busy.value) return;
  touchInteraction();
  final cfg = AiCompanionStorage.configNotifier.value;
  if (!cfg.isReady) { SmartDialog.showToast('请先填写 API Key'); Get.toNamed('/aiSetting'); return; }
  final page = AiPageContextTracker.current.value;
  if (page == null || page.kind != AiPageKind.video) { SmartDialog.showToast('请在视频页使用省流笔记'); return; }
  busy.value = true;
  messages.add(const AiBubbleMessage(role: 'user', text: '一键生成省流课代表章节笔记'));
  try {
    final sys = await AiContextBuilder.buildSystemPrompt(config: cfg, includeSubtitles: true);
    final res = await AiCompanionClient.chatCompletion(
      config: cfg, systemPrompt: sys, history: const [],
      userPrompt: '扮演省流课代表，严格基于字幕或时间轴输出结构化重点笔记，每条用 "[MM:SS] 核心结论" 换行排列，无字幕请如实说明严禁编造。',
    );
    triggerMood(PetMood.smug);
    messages.add(AiBubbleMessage(role: 'assistant', text: res.reply, badge: '省流笔记 · 点时间戳跳转 · 长按复制'));
  } catch (e) {
    messages.add(AiBubbleMessage(role: 'assistant', text: '$e'));
  } finally { busy.value = false; }
}  Future<void> generateCatchUp() async { if (busy.value) return; touchInteraction(); final cfg = AiCompanionStorage.configNotifier.value; if (!cfg.isReady) { SmartDialog.showToast('请先填写 API Key'); Get.toNamed('/aiSetting'); return; } final page = AiPageContextTracker.current.value; if (page == null || (page.kind != AiPageKind.video && page.kind != AiPageKind.live)) { SmartDialog.showToast('请在视频或直播播放页使用「刚发生啥了」'); return; } busy.value = true; messages.add(const AiBubbleMessage(role: 'user', text: '刚刚发生了啥？')); try { final sys = await AiContextBuilder.buildSystemPrompt(config: cfg, includeSubtitles: page.kind == AiPageKind.video); final prompt = page.kind == AiPageKind.live ? '结合最近30秒直播弹幕与近1分钟直播滚动记录，用不超过3句话简洁总结刚刚发生了啥，没有足够信息请如实说明严禁编造。' : '结合视频已看剧情时间轴或字幕，用不超过3句话简洁总结刚刚发生了啥，没有足够信息请如实说明严禁编造。'; final res = await AiCompanionClient.chatCompletion(config: cfg, systemPrompt: sys, history: const [], userPrompt: prompt); triggerMood(PetMood.fromString(res.mood)); messages.add(AiBubbleMessage(role: 'assistant', text: res.reply, badge: '刚发生啥了')); } catch (e) { messages.add(AiBubbleMessage(role: 'assistant', text: '$e')); } finally { busy.value = false; } }
  

void startDrag() {
    touchInteraction();
    isDragging.value = true;
    _moodRevertTimer?.cancel();
    mood.value = PetMood.drag;
  }

  void endDrag() {
    isDragging.value = false;
    mood.value = PetMood.idle;
    touchInteraction();
  }

  void handleDoubleTap() {
    touchInteraction();
    peekExpandedInFullscreen.value = true;
    triggerMood(PetMood.laugh);
    final line = _doubleTapLines[_rng.nextInt(_doubleTapLines.length)];
    showQuickBubble(line);
  }

  
Future<void> startVoiceHold() async {
  if (busy.value || isListening.value || !Platform.isAndroid) return;
  touchInteraction();
  peekExpandedInFullscreen.value = true;
  try {
    final started = await _voiceChannel.invokeMethod<bool>('start') ?? false;
    if (!started) {
      SmartDialog.showToast('请先授予麦克风权限后再按住说话');
      return;
    }
    isListening.value = true;
    _duckPlayerForVoice();
    triggerMood(PetMood.idle);
    showQuickBubble('🎤 正在聆听，松手发送指令...', duration: const Duration(seconds: 30));
  } catch (_) {
    SmartDialog.showToast('无法启动录音');
  }
}

Future<void> cancelVoiceHold() async {
  if (!isListening.value) return;
  isListening.value = false;
  _restorePlayerAfterVoice();
  try {
    await _voiceChannel.invokeMethod<void>('cancel');
  } catch (_) {}
}

Future<void> stopVoiceHoldAndSend() async {
  if (!isListening.value) return;
  isListening.value = false;
  _restorePlayerAfterVoice();
  String? path;
  try {
    path = await _voiceChannel.invokeMethod<String>('stop');
  } catch (_) {}
  if (path == null || path.isEmpty) {
    showQuickBubble('说话时间太短啦，再试一次~', duration: const Duration(seconds: 2));
    return;
  }
  final cfg = AiCompanionStorage.configNotifier.value;
  if (!cfg.isReady) {
    try { File(path).deleteSync(); } catch (_) {}
    SmartDialog.showToast('请先在 AI 设置中填写 API Key');
    Get.toNamed('/aiSetting');
    return;
  }
  busy.value = true;
  showQuickBubble('正在识别语音...', duration: const Duration(seconds: 10));
  try {
    final text = await AiCompanionClient.transcribeAudio(config: cfg, filePath: path);
    if (text.trim().isEmpty) {
      showQuickBubble('没听清，再说一遍试试~', duration: const Duration(seconds: 3));
      return;
    }
    busy.value = false;
    await sendText(text);
  } catch (e) {
    showQuickBubble('$e', duration: const Duration(seconds: 4));
  } finally {
    busy.value = false;
    try { File(path).deleteSync(); } catch (_) {}
  }
}

void openPanel() {
    touchInteraction();
    peekExpandedInFullscreen.value = true;
    expanded.value = true;
  }

  void togglePanel() {
    touchInteraction();
    peekExpandedInFullscreen.value = true;
    expanded.value = !expanded.value;
  }

  void setAutoCompanion(bool value) {
    touchInteraction();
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
    touchInteraction();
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
    final cfg = AiCompanionStorage.configNotifier.value;
    if (!cfg.enabled || !cfg.isReady || !autoCompanion.value) return;
    final page = AiPageContextTracker.current.value;
    if (page == null || page.kind != AiPageKind.live) return;

    final rawDm = page.recentDanmakuProvider?.call() ?? const <String>[];
    if (rawDm.length < 6) return;

    try {
      final sameModel =
          cfg.primary.model.trim() == cfg.resolveSummary().model.trim();
      String? dmSummary;
      if (!sameModel) {
        final summaryRes = await AiCompanionClient.summarizeDanmaku(
          config: cfg,
          recentDanmaku: rawDm,
        );
        if (!summaryRes.isHighlight || summaryRes.summary.isEmpty) return;
        if (summaryRes.summary == _lastHighlightSig) return;
        _lastHighlightSig = summaryRes.summary;
        dmSummary = summaryRes.summary;
      } else {
        final sig = rawDm.take(6).join('|');
        if (sig == _lastHighlightSig) return;
        _lastHighlightSig = sig;
      }

      busy.value = true;
      final sysPrompt = await AiContextBuilder.buildSystemPrompt(
        config: cfg,
        danmakuSummaryOverride: dmSummary,
      );
      final res = await AiCompanionClient.chatCompletion(
        config: cfg,
        systemPrompt: sysPrompt,
        history: _recentHistory(),
        userPrompt: sameModel
            ? '看看最近30秒直播弹幕，如果确实有高能或有趣梗，请自然吐槽或搭一句话（不超过2句）；如果没有明显高能，回复里只写“SKIP”。'
            : '直播间刚刚出现高能弹幕，请你自然地主动吐槽或搭一句话（不超过2句）。',
      );
      if (sameModel && res.reply.trim().toUpperCase() == 'SKIP') return;
      triggerMood(PetMood.fromString(res.mood));
      messages.add(
        AiBubbleMessage(
          role: 'assistant',
          text: res.reply,
          badge: res.usedFallback ? '高能陪看 · 兜底' : '高能陪看',
        ),
      );
      if (!expanded.value) {
        showQuickBubble(res.reply, duration: const Duration(seconds: 5));
      }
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

  String _resolveGlossarySlot(String name, String glossary) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || glossary.trim().isEmpty) return trimmed;
    for (final rawLine in glossary.split(RegExp(r'[\r\n]+'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final parts = line.split(RegExp(r'\s*(?:=|->|=>|:|：)\s*'));
      if (parts.length >= 2) {
        final alias = parts[0].trim();
        final target = parts[1].trim();
        if (alias.isNotEmpty && target.isNotEmpty && trimmed.toLowerCase() == alias.toLowerCase()) {
          return target;
        }
      }
    }
    return trimmed;
  }

  Future<bool> _tryHandleLocalCommand(String text) async {
    final t = text.replaceAll(RegExp(r'[\s，。！？,.!?~～]+'), '');
    String? route;
    String? label;
    if (t == '打开设置' || t == '进入设置' || t == '系统设置') {
      route = '/setting';
      label = '打开设置';
    } else if (t == '打开AI设置' || t == '打开ai设置' || t == 'AI设置' || t == 'ai设置' || t == '搭子设置') {
      route = '/aiSetting';
      label = '打开 AI 设置';
    } else if (t == '打开收藏' || t == '我的收藏' || t == '收藏夹' || t == '打开搜藏' || t == '我的搜藏') {
      route = '/fav';
      label = '打开我的收藏';
    } else if (t == '稍后再看' || t == '打开稍后再看') {
      route = '/later';
      label = '打开稍后再看';
    } else if (t == '历史记录' || t == '打开历史记录' || t == '观看历史') {
      route = '/history';
      label = '打开观看历史';
    } else if (t == '打开动态' || t == '关注动态' || t == '看动态' || t == '打开动太' || t == '关注动太') {
      route = '/dynamics';
      label = '打开关注动态';
    } else if (t == '打开热门' || t == '热门视频') {
      route = '/hot';
      label = '打开热门';
    } else if (t == '打开私信' || t == '我的消息' || t == '看私信') {
      route = '/whisper';
      label = '打开私信消息';
    } else if (t == '弹幕屏蔽' || t == '屏蔽词设置') {
      route = '/danmakuBlock';
      label = '打开弹幕屏蔽设置';
    } else if (t == '返回' || t == '返回上一页' || t == '退回上一页') {
      messages.add(AiBubbleMessage(role: 'user', text: text));
      Get.back();
      const msg = '好嘞，已帮你返回上一页~';
      messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '快捷直达'));
      if (!expanded.value) showQuickBubble(msg);
      return true;
    }

    if (route != null && label != null) {
      messages.add(AiBubbleMessage(role: 'user', text: text));
      Get.toNamed(route);
      final msg = '好嘞，已为你$label~';
      messages.add(AiBubbleMessage(role: 'assistant', text: msg, badge: '快捷直达'));
      if (!expanded.value) showQuickBubble(msg);
      return true;
    }

    final player = PlPlayerController.instance;
    if (player != null) {
      if (t == '暂停' || t == '暂停播放' || t == '先暂停' || t == '战停') {
        messages.add(AiBubbleMessage(role: 'user', text: text));
        await player.pause();
        const msg = '好嘞，已帮你暂停播放~';
        messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '播控直达'));
        if (!expanded.value) showQuickBubble(msg);
        return true;
      }
      if (t == '继续' || t == '继续播放' || t == '恢复播放' || t == '播放') {
        messages.add(AiBubbleMessage(role: 'user', text: text));
        await player.play();
        const msg = '已继续播放~';
        messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '播控直达'));
        if (!expanded.value) showQuickBubble(msg);
        return true;
      }
      if (t == '开小窗' || t == '打开小窗' || t == '画中画' || t == '开启小窗' || t == '开小床' || t == '打开小床' || t == '开小创') {
        messages.add(AiBubbleMessage(role: 'user', text: text));
        player.enterPip();
        const msg = '已开启画中画小窗~';
        messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '播控直达'));
        return true;
      }
      if (t == '关弹幕' || t == '关闭弹幕' || t == '隐藏弹幕' || t == '关蛋幕' || t == '观弹幕') {
        messages.add(AiBubbleMessage(role: 'user', text: text));
        player.enableShowDanmakuAdaptive.value = false;
        const msg = '已关闭弹幕~';
        messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '播控直达'));
        if (!expanded.value) showQuickBubble(msg);
        return true;
      }
      if (t == '开弹幕' || t == '打开弹幕' || t == '显示弹幕' || t == '开蛋幕') {
        messages.add(AiBubbleMessage(role: 'user', text: text));
        player.enableShowDanmakuAdaptive.value = true;
        const msg = '已打开弹幕~';
        messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '播控直达'));
        if (!expanded.value) showQuickBubble(msg);
        return true;
      }
      if (t.contains('倍速') || t.contains('倍数') || t == '原速' || t == '正常速度') {
        double? spd;
        if (t.contains('2') || t.contains('二') || t.contains('两')) spd = 2.0;
        else if (t.contains('1.5') || t.contains('一点五')) spd = 1.5;
        else if (t.contains('1.25')) spd = 1.25;
        else if (t.contains('0.5')) spd = 0.5;
        else if (t.contains('1') || t.contains('一') || t.contains('原速') || t.contains('正常')) spd = 1.0;
        if (spd != null) {
          messages.add(AiBubbleMessage(role: 'user', text: text));
          await player.setPlaybackSpeed(spd);
          final msg = '已切换到 ${spd}x 倍速~';
          messages.add(AiBubbleMessage(role: 'assistant', text: msg, badge: '播控直达'));
          if (!expanded.value) showQuickBubble(msg);
          return true;
        }
      }
      if (!player.isLive && (t.startsWith('快进') || t.startsWith('快退') || t.startsWith('后退'))) {
        final isBack = t.startsWith('快退') || t.startsWith('后退');
        final m = RegExp(r'(\d+)').firstMatch(t);
        final sec = int.tryParse(m?.group(1) ?? '') ?? 15;
        final target = (player.position.value + (isBack ? -sec : sec)).clamp(0, 86400);
        messages.add(AiBubbleMessage(role: 'user', text: text));
        await player.seekTo(Duration(seconds: target));
        final msg = '已${isBack ? "快退" : "快进"} $sec 秒~';
        messages.add(AiBubbleMessage(role: 'assistant', text: msg, badge: '播控直达'));
        if (!expanded.value) showQuickBubble(msg);
        return true;
      }
    }
    if (t == '一键三连' || t == '帮我三连' || t == '三连' || t == '一建三连' || t == '一键散莲' || t == '帮我散莲') {
      final tripleFn = AiPageContextTracker.current.value?.onTripleAction;
      if (tripleFn != null) {
        messages.add(AiBubbleMessage(role: 'user', text: text));
        await tripleFn();
        triggerMood(PetMood.laugh);
        const msg = '搞定！已经帮你一键三连啦~';
        messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '播控直达'));
        if (!expanded.value) showQuickBubble(msg);
        return true;
      }
    }

    if (t.contains('谁在播') || t.contains('谁开播')) {
      messages.add(AiBubbleMessage(role: 'user', text: text));
      busy.value = true;
      try {
        final res = await LiveHttp.liveFollow(1);
        if (res case Success(:final response)) {
          final list = response.list ?? const [];
          if (list.isEmpty) {
            const msg = '你关注的 UP 主当前都没在播哦~';
            messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '开播查询'));
            if (!expanded.value) showQuickBubble(msg);
          } else {
            final top = list.take(6).toList();
            final actions = top
                .map(
                  (e) => AiBubbleAction(
                    label: '${e.uname} · ${e.title}',
                    onTap: () {
                      expanded.value = false;
                      PageUtils.toLiveRoom(e.roomid);
                    },
                  ),
                )
                .toList();
            final msg = '当前有 ${list.length} 位关注主播开播中（点击直达）：';
            messages.add(AiBubbleMessage(role: 'assistant', text: msg, badge: '开播查询', actions: actions));
            if (!expanded.value) {
              showQuickBubble(
                '${list.first.uname} 等 ${list.length} 人正在直播：${list.first.title}',
                duration: const Duration(seconds: 5),
              );
            }
          }
          return true;
        }
      } catch (_) {} finally {
        busy.value = false;
      }
    }

    if (t.contains('刚才看') || t.contains('最近看') || t.contains('上次看')) {
      messages.add(AiBubbleMessage(role: 'user', text: text));
      busy.value = true;
      try {
        final res = await UserHttp.historyList(type: 'all', ps: 5);
        if (res case Success(:final response)) {
          final list = response.list ?? const [];
          if (list.isEmpty) {
            const msg = '最近还没有观看历史记录哦~';
            messages.add(const AiBubbleMessage(role: 'assistant', text: msg, badge: '历史找回'));
            if (!expanded.value) showQuickBubble(msg);
          } else {
            final top = list.take(4).map((e) => '• ${e.title ?? "未知标题"} (${e.authorName ?? ""})').join('\n');
            final msg = '你最近看过这些：\n$top';
            messages.add(AiBubbleMessage(role: 'assistant', text: msg, badge: '历史找回'));
            if (!expanded.value) {
              showQuickBubble(
                '最近看过：${list.first.title ?? ""}',
                duration: const Duration(seconds: 5),
              );
            }
          }
          return true;
        }
      } catch (_) {} finally {
        busy.value = false;
      }
    }
    return false;
  }

  Future<void> sendText(String input) async {
    final text = input.trim();
    if (text.isEmpty || busy.value) return;
    touchInteraction();
    if (await _tryHandleLocalCommand(text)) return;
    var effectiveText = text;
    final cfgForSlot = AiCompanionStorage.configNotifier.value;
    if (cfgForSlot.glossary.trim().isNotEmpty) {
      final slotRe = RegExp(r'^(打开|去看|去|搜一下|搜索|找一下)(.+?)(?:的)?(直播间|主页|空间|视频)?$');
      final m = slotRe.firstMatch(text.replaceAll(RegExp(r'[\s，。！？,.!?~～]+$'), ''));
      if (m != null) {
        final rawSlot = (m.group(2) ?? '').trim();
        final resolved = _resolveGlossarySlot(rawSlot, cfgForSlot.glossary);
        if (resolved != rawSlot) {
          effectiveText = '${m.group(1) ?? ""}$resolved${m.group(3) ?? ""}';
        }
      }
    }
    final cfg = AiCompanionStorage.configNotifier.value;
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
        userPrompt: effectiveText,
      );
      triggerMood(PetMood.fromString(res.mood));
      final actionNote = await AiIntentDispatcher.dispatch(res);
      final badgeParts = <String>[
        ?actionNote,
        if (res.usedFallback) '已切兜底',
      ];
      messages.add(
        AiBubbleMessage(
          role: 'assistant',
          text: res.reply,
          badge: badgeParts.isEmpty ? null : badgeParts.join(' · '),
        ),
      );
      if (!expanded.value) {
        showQuickBubble(res.reply, duration: const Duration(seconds: 5));
      }
    } catch (e) {
      messages.add(AiBubbleMessage(role: 'assistant', text: '$e'));
    } finally {
      busy.value = false;
    }
  }

  Future<void> lookAtFrame() async {
    if (busy.value) return;
    touchInteraction();
    peekExpandedInFullscreen.value = true;
    final cfg = AiCompanionStorage.configNotifier.value;
    if (!cfg.isReady) {
      SmartDialog.showToast('请先在「设置 - AI 助手与搭子」填写 API Key');
      Get.toNamed('/aiSetting');
      return;
    }
    final page = AiPageContextTracker.current.value;
    if (page?.captureFrame == null) {
      SmartDialog.showToast('请在视频或直播播放页长按或点击「」');
      return;
    }

    busy.value = true;
    showQuickBubble('盯——让我看看画面里发生了啥...', duration: const Duration(seconds: 4));
    messages.add(const AiBubbleMessage(role: 'user', text: '看一眼当前画面'));
    try {
      final bytes = await page!.captureFrame!.call();
      if (bytes == null || bytes.isEmpty) {
        const tip = '当前播放器内核暂未返回画面帧（Media3 纹理模式暂不支持直接截帧，切回 mpv 或纯文字提问即可）。';
        messages.add(const AiBubbleMessage(role: 'assistant', text: tip));
        showQuickBubble(tip, duration: const Duration(seconds: 4));
        return;
      }
      final sysPrompt = await AiContextBuilder.buildSystemPrompt(
        config: cfg,
        includeJsonProtocol: true,
      );
      final res = await AiCompanionClient.visionCompletion(
        config: cfg,
        imageBytes: bytes,
        prompt: '看一眼当前播放器画面，结合上下文和弹幕自然地吐槽或点评 2-3 句，并按 JSON 返回 reply 与 mood。',
        systemPrompt: sysPrompt,
      );
      triggerMood(
        res.mood == 'idle' ? PetMood.smug : PetMood.fromString(res.mood),
      );
      messages.add(
        AiBubbleMessage(
          role: 'assistant',
          text: res.reply,
          badge: '视觉识图',
        ),
      );
      if (!expanded.value) {
        showQuickBubble(res.reply, duration: const Duration(seconds: 5));
      }
    } catch (e) {
      messages.add(AiBubbleMessage(role: 'assistant', text: '$e'));
      showQuickBubble('$e', duration: const Duration(seconds: 4));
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

class _AiCompanionOverlayState extends State<AiCompanionOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  double get _avatarSize => AiFloatingController.instance.usePetAvatar.value ? 68.0 : 44.0;

  double _dx = 12;
  double _dy = 220;
  double _portraitDy = 220;
  bool _portraitSnappedLeft = false;
  bool _wasFullScreen = false;
  bool _initializedPos = false;
  bool _snappedLeft = false;
  bool _snappedBottom = false;

  late final AnimationController _springCtrl;
  Animation<double>? _springAnim;

  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _springCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        if (_springAnim != null && mounted) {
          setState(() {
            _dx = _springAnim!.value;
          });
        }
      });
    AiAvatarThemeManager.init();
    AiFloatingController.instance.syncAutoTimer();
    WidgetsBinding.instance.addObserver(this);
    AiFloatingController.instance.startFollowLiveMonitor();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AiFloatingController.instance.startFollowLiveMonitor();
      AiFloatingController.instance.syncAutoTimer();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      AiFloatingController.instance.stopFollowLiveMonitor();
      AiFloatingController.instance._stopAutoTimer();
      AiFloatingController.instance._inactivityTimer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _springCtrl.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _snapToEdge(double screenWidth, double velocityX, {double? screenHeight, bool isFullScreen = false}) {
    HapticFeedback.selectionClick();
    final centerX = _dx + _avatarSize / 2;
    final bool snapLeft = velocityX.abs() > 350
        ? velocityX < 0
        : centerX < screenWidth / 2;
    _snappedLeft = snapLeft;
    if (isFullScreen && screenHeight != null && (_dy + _avatarSize) >= screenHeight * 0.82) {
      _snappedBottom = true;
      final ctrl = AiFloatingController.instance;
      ctrl.peekExpandedInFullscreen.value = false;
      if (!ctrl.isDragging.value) ctrl.mood.value = PetMood.idle;
      setState(() {
        _dx = _dx.clamp(12.0, (screenWidth - _avatarSize - 12.0).clamp(12.0, 3000.0));
        _dy = (screenHeight - _avatarSize + 6.0).clamp(0.0, 3000.0);
      });
      return;
    }
    _snappedBottom = false;
    final targetX = snapLeft ? 0.0 : (screenWidth - _avatarSize).clamp(0.0, 3000.0);

    final sim = SpringSimulation(
      const SpringDescription(mass: 1.0, stiffness: 260.0, damping: 20.0),
      _dx,
      targetX,
      velocityX / 1000.0,
    );
    _springAnim = _springCtrl;
    _springCtrl.animateWith(sim);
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
    final isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;

    if (!_initializedPos && size.width > 0) {
      _dx = (size.width - _avatarSize).clamp(0.0, 3000.0);
      _snappedLeft = false;
      _dy = (size.height * 0.58)
          .clamp(pad.top + 56, size.height - pad.bottom - _avatarSize - 64);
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
          final isDragging = ctrl.isDragging.value;
          final quickText = ctrl.quickBubble.value;
          final lowPower = ctrl.lowPowerIdle.value;
          final isFullScreenPlayer =
              (PlPlayerController.instance?.isFullScreen.value ?? false) ||
                  isLandscape;

          if (isFullScreenPlayer != _wasFullScreen) {
            final enteringFs = isFullScreenPlayer;
            _wasFullScreen = enteringFs;
            if (enteringFs) {
              _portraitDy = _dy;
              _portraitSnappedLeft = _snappedLeft;
            }
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _springCtrl.stop();
              _snappedBottom = false;
              final curSize = MediaQuery.sizeOf(context);
              final curPad = MediaQuery.viewPaddingOf(context);
              if (enteringFs) {
                final fsW = curSize.width > curSize.height ? curSize.width : curSize.height;
                final fsH = curSize.width > curSize.height ? curSize.height : curSize.width;
                final fsMinY = fsH * 0.14;
                final fsMaxY = (fsH * 0.70 - _avatarSize).clamp(fsMinY, 3000.0);
                _snappedLeft = _portraitSnappedLeft;
                setState(() {
                  _dx = _snappedLeft ? 0.0 : (fsW - _avatarSize).clamp(0.0, 3000.0);
                  _dy = _dy.clamp(fsMinY, fsMaxY);
                });
              } else {
                ctrl._peekReturnTimer?.cancel();
                ctrl.peekExpandedInFullscreen.value = false;
                if (!ctrl.isDragging.value) ctrl.mood.value = PetMood.idle;
                final pW = curSize.width < curSize.height ? curSize.width : curSize.height;
                final pH = curSize.width < curSize.height ? curSize.height : curSize.width;
                final pTargetX = _portraitSnappedLeft ? 0.0 : (pW - _avatarSize).clamp(0.0, 3000.0);
                final pMinY = curPad.top + 12.0;
                final pMaxY = (pH - curPad.bottom - _avatarSize - 8.0).clamp(pMinY, 3000.0);
                setState(() {
                  _dx = pTargetX;
                  _dy = _portraitDy.clamp(pMinY, pMaxY);
                  _snappedLeft = _portraitSnappedLeft;
                });
              }
            });
          }

          final shouldPeek = !isExpanded &&
              !isDragging &&
              quickText == null &&
              !ctrl.peekExpandedInFullscreen.value &&
              ctrl.mood.value == PetMood.idle;

          final effectiveSnappedBottom = isFullScreenPlayer && _snappedBottom;
          final maxVisibleX = (size.width - _avatarSize - 4).clamp(4.0, 3000.0);
          double renderX = _dx.clamp(4.0, maxVisibleX);
          if (!effectiveSnappedBottom && !isExpanded && !isDragging && !_springCtrl.isAnimating) {
            _snappedLeft = (_dx + _avatarSize / 2) < size.width / 2;
            renderX = _snappedLeft ? 4.0 : maxVisibleX;
          }

          final minY = isFullScreenPlayer ? (size.height * 0.14) : (pad.top + 12.0);
          final dragMaxY = (size.height - pad.bottom - _avatarSize - 4.0).clamp(minY, 3000.0);
          final maxY = isFullScreenPlayer
              ? (effectiveSnappedBottom
                  ? (size.height - _avatarSize + 6.0).clamp(minY, 3000.0)
                  : (size.height * 0.78 - _avatarSize).clamp(minY, dragMaxY))
              : (size.height - pad.bottom - _avatarSize - 8.0).clamp(minY, 3000.0);

          double renderY = _dy.clamp(minY, maxY);
          if (shouldPeek && !isDragging && !_springCtrl.isAnimating) {
            if (effectiveSnappedBottom) {
              renderX = _dx.clamp(12.0, (size.width - _avatarSize - 12.0).clamp(12.0, 3000.0));
              renderY = (size.height - _avatarSize + 6.0).clamp(0.0, 3000.0);
            } else {
              renderX = _snappedLeft ? 0.0 : (size.width - _avatarSize).clamp(0.0, 3000.0);
            }
          }

          final avatarOpacity = shouldPeek
              ? (isFullScreenPlayer ? 0.32 : 0.82)
              : (lowPower ? 0.78 : 1.0);

          final bubbleOnLeft = !_snappedLeft;
          final bubbleTop = (renderY - 56).clamp(pad.top + 8, size.height - 120);

          return Stack(
            children: [
              if (isExpanded)
                Positioned(
                  left: _snappedLeft ? 12 : null,
                  right: _snappedLeft ? null : 12,
                  bottom: MediaQuery.viewInsetsOf(context).bottom + pad.bottom + 14,
                  child: _buildPanel(context, size),
                ),
              if (quickText != null && !isExpanded)
                Positioned(
                  top: bubbleTop,
                  left: bubbleOnLeft ? null : (renderX + _avatarSize * 0.55).clamp(12.0, size.width - 210),
                  right: bubbleOnLeft ? (size.width - renderX - _avatarSize * 0.45).clamp(12.0, size.width - 210) : null,
                  child: Material(
                      color: Colors.transparent,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 210),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE6161922),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0x5593C5FD)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x55000000),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(quickText, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.35)),
                            if (ctrl.quickBubbleActionLabel.value != null && ctrl._quickBubbleAction != null) ...[
                              const SizedBox(height: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: ctrl._quickBubbleAction,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: const Color(0xFFFB7299), borderRadius: BorderRadius.circular(10)),
                                  child: Text('[ ${ctrl.quickBubbleActionLabel.value} ]', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ),
              if (!isExpanded)
              AnimatedPositioned(
                duration: isDragging
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                left: renderX,
                top: renderY,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: avatarOpacity,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onPanStart: (_) {
                      _springCtrl.stop();
                      ctrl.startDrag();
                    },
                    onPanUpdate: (d) {
                      setState(() {
                        _dx = (_dx + d.delta.dx).clamp(0.0, size.width - _avatarSize);
                        _dy = (_dy + d.delta.dy).clamp(minY, isFullScreenPlayer ? dragMaxY : maxY);
                      });
                    },
                    onPanEnd: (d) {
                      ctrl.endDrag();
                      _snapToEdge(size.width, d.velocity.pixelsPerSecond.dx, screenHeight: size.height, isFullScreen: isFullScreenPlayer);
                    },
                    onPanCancel: () {
                      ctrl.endDrag();
                      _snapToEdge(size.width, 0, screenHeight: size.height, isFullScreen: isFullScreenPlayer);
                    },
                    onTap: () {
                      if (shouldPeek) {
                        ctrl.wakeFromPeek(autoReturn: true);
                      } else {
                        ctrl.togglePanel();
                      }
                    },
                    onDoubleTap: ctrl.handleDoubleTap,
                    onLongPressStart: (_) => ctrl.startVoiceHold(),
                    onLongPressEnd: (_) => ctrl.stopVoiceHoldAndSend(),
                    onLongPressCancel: ctrl.cancelVoiceHold,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ctrl.usePetAvatar.value ? PetAvatarWidget(mood: shouldPeek ? (effectiveSnappedBottom ? PetMood.peekBottom : PetMood.peek) : ctrl.mood.value, size: _avatarSize, lowPower: lowPower, freezeAnimation: lowPower, flipX: shouldPeek && !effectiveSnappedBottom && _snappedLeft) : Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xCC1B1F2A), shape: BoxShape.circle, border: Border.all(color: isExpanded ? const Color(0xFF60A5FA) : const Color(0x55FFFFFF), width: 1.2), boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 8, offset: Offset(0, 3))]), child: Icon(isExpanded ? Icons.close_rounded : Icons.auto_awesome_rounded, size: 20, color: Colors.white)),
                        if (ctrl.busy.value)
                          const Positioned(
                            right: 6,
                            top: 6,
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF93C5FD),
                              ),
                            ),
                          ),
                      ],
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
    final panelW = (screenSize.width - 24).clamp(280.0, 356.0);
    final panelH = (screenSize.height * 0.42).clamp(240.0, 400.0);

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
                    tooltip: '切换形象/悬浮球', color: Colors.white70, icon: Icon(ctrl.usePetAvatar.value ? Icons.circle_outlined : Icons.pets_outlined), onPressed: () => ctrl.setUsePetAvatar(!ctrl.usePetAvatar.value)), IconButton(iconSize: 18, padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 28, minHeight: 28), tooltip: '清空',
                    color: Colors.white70,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: ctrl.messages.clear,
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
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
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
                  const SizedBox(width: 6),
Obx(() { final p = AiPageContextTracker.current.value; if (p == null || (p.kind != AiPageKind.video && p.kind != AiPageKind.live)) return const SizedBox.shrink(); return Row(mainAxisSize: MainAxisSize.min, children: [InkWell(borderRadius: BorderRadius.circular(14), onTap: () async { await ctrl.generateCatchUp(); _scrollBottom(); }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: const Color(0x33F59E0B), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x66F59E0B))), child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.history_rounded, size: 14, color: Colors.white), SizedBox(width: 4), Text('刚发生啥了', style: TextStyle(color: Colors.white, fontSize: 11.5))]))), const SizedBox(width: 6)]); }),
                  Obx(() { final deep = ctrl.deepWatchMode.value; return InkWell(borderRadius: BorderRadius.circular(12), onTap: () => ctrl.setDeepWatchMode(!deep), child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: deep ? const Color(0x55FB7299) : const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(12)), child: Text(deep ? '深度看片' : '极速模式', style: const TextStyle(color: Colors.white, fontSize: 11)))); }),
                  const SizedBox(width: 6),
                  Obx(() { final p = AiPageContextTracker.current.value; if (p?.kind != AiPageKind.video) return const SizedBox.shrink(); final isLong = (p?.durationSecondsProvider?.call() ?? 0) >= 600; return Row(mainAxisSize: MainAxisSize.min, children: [InkWell(borderRadius: BorderRadius.circular(12), onTap: () async { await ctrl.generateSummaryNotes(); _scrollBottom(); }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: isLong ? const Color(0x55FB7299) : const Color(0x33A78BFA), borderRadius: BorderRadius.circular(12)), child: Text(isLong ? '✨省流笔记' : '省流笔记', style: const TextStyle(color: Colors.white, fontSize: 11)))), const SizedBox(width: 6), InkWell(borderRadius: BorderRadius.circular(12), onTap: () async { await ctrl.generateReplyInsights(); _scrollBottom(); }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: const Color(0x3334D399), borderRadius: BorderRadius.circular(12)), child: const Text('热评避坑', style: TextStyle(color: Colors.white, fontSize: 11))))]); }),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '陪看',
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
                        '单击展开对话 · 双击戳我拍手 · 长按看画面吐槽\n试试说：“打开某某的直播间”或“搜一下某某视频”',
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
                    final rawFace = Pref.userInfoCache?.face ?? '';
          final userFace = rawFace.startsWith('http://') ? rawFace.replaceFirst('http://', 'https://') : rawFace;
          final Widget avatarWidget = ClipOval(
            child: isUser
                ? (userFace.isNotEmpty
                    ? Image.network(userFace, width: 28, height: 28, cacheWidth: 96, cacheHeight: 96, fit: BoxFit.cover, errorBuilder: (_, _, _) => const CircleAvatar(radius: 14, backgroundColor: Color(0xFF2563EB), child: Icon(Icons.person, size: 16, color: Colors.white)))
                    : const CircleAvatar(radius: 14, backgroundColor: Color(0xFF2563EB), child: Icon(Icons.person, size: 16, color: Colors.white)))
                : Container(width: 34, height: 34, color: const Color(0x22FFFFFF), child: Transform.scale(scale: 1.45, alignment: const Alignment(0, -0.55), child: const PetAvatarWidget(mood: PetMood.idle, size: 34, freezeAnimation: true))),
          );
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!isUser) ...[avatarWidget, const SizedBox(width: 6)],
                Flexible(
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
                              Text(m.text, style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35)),
                              if (m.actions != null && m.actions!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: m.actions!
                                      .map(
                                        (act) => InkWell(
                                          borderRadius: BorderRadius.circular(10),
                                          onTap: act.onTap,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0x3360A5FA),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(color: const Color(0x6693C5FD)),
                                            ),
                                            child: Text(
                                              act.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.white, fontSize: 11.5),
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ],
                              if (!isUser)
                                ...() { final ms = RegExp(r'\[(\d{1,2}):(\d{2})\]').allMatches(m.text).toList(); if (ms.isEmpty) return const <Widget>[]; return <Widget>[const SizedBox(height: 5), Wrap(spacing: 5, runSpacing: 4, children: ms.take(8).map((mm) { final sec = (int.tryParse(mm.group(1) ?? '') ?? 0) * 60 + (int.tryParse(mm.group(2) ?? '') ?? 0); return InkWell(onTap: () { PlPlayerController.seekToIfExists(Duration(seconds: sec)); SmartDialog.showToast('已跳转 ${mm.group(0)}'); }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0x4460A5FA), borderRadius: BorderRadius.circular(8)), child: Text('⏩ ${mm.group(0)}', style: const TextStyle(color: Color(0xFFBFDBFE), fontSize: 11)))); }).toList())]; }(),
                            ],
                          ),
                        ),
                      ),
                    ),
                          if (isUser) ...[const SizedBox(width: 6), avatarWidget],
                        ],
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
                          _inputCtrl.value = TextEditingValue.empty;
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
                              _inputCtrl.value = TextEditingValue.empty;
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
