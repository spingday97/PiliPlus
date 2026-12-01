import 'dart:typed_data';

import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/live/live_follow/item.dart';
import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:get/get.dart';

enum AiPageKind { general, live, video }

class AiActivePageContext {
  final AiPageKind kind;
  final String title;
  final String author;
  final String? roomId;
  final String? bvid;
  final int Function()? positionSecondsProvider;
  final List<String> Function()? recentDanmakuProvider;
  final Future<Uint8List?> Function()? captureFrame;

  const AiActivePageContext({
    required this.kind,
    this.title = '',
    this.author = '',
    this.roomId,
    this.bvid,
    this.positionSecondsProvider,
    this.recentDanmakuProvider,
    this.captureFrame,
  });
}

abstract final class AiPageContextTracker {
  static final Rxn<AiActivePageContext> current = Rxn<AiActivePageContext>();

  static void register(AiActivePageContext ctx) {
    current.value = ctx;
  }

  static void unregister(AiPageKind kind, {String? id}) {
    final cur = current.value;
    if (cur == null || cur.kind != kind) return;
    if (id != null && cur.roomId != id && cur.bvid != id) return;
    current.value = null;
  }
}

class AiContextBuilder {
  static List<LiveFollowItem> _cachedLiveFollow = const [];
  static DateTime? _lastFollowFetch;

  static Future<List<LiveFollowItem>> _getFollowedLiveList() async {
    final now = DateTime.now();
    if (_lastFollowFetch != null &&
        now.difference(_lastFollowFetch!) < const Duration(seconds: 60) &&
        _cachedLiveFollow.isNotEmpty) {
      return _cachedLiveFollow;
    }
    try {
      final res = await LiveHttp.liveFollow(1);
      if (res case Success(:final response)) {
        final list = response.list ?? const <LiveFollowItem>[];
        _cachedLiveFollow = list.take(20).toList();
        _lastFollowFetch = now;
        return _cachedLiveFollow;
      }
    } catch (_) {}
    return _cachedLiveFollow;
  }

  static String compressDanmakuLocal(List<String> raw) {
    if (raw.isEmpty) return '';
    final freq = <String, int>{};
    final unique = <String>[];
    final seen = <String>{};
    for (final line in raw) {
      final t = line.trim();
      if (t.isEmpty) continue;
      if (t.length <= 4) {
        freq[t] = (freq[t] ?? 0) + 1;
      } else if (seen.add(t)) {
        unique.add(t);
      } else {
        freq[t] = (freq[t] ?? 1) + 1;
      }
    }
    final sb = StringBuffer();
    final hot = freq.entries.where((e) => e.value >= 2).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (hot.isNotEmpty) {
      sb.writeln('高频弹幕：${hot.take(6).map((e) => '${e.key}×${e.value}').join(', ')}');
    }
    final tail = unique.length > 18 ? unique.sublist(unique.length - 18) : unique;
    if (tail.isNotEmpty) {
      sb.writeln(tail.map((e) => '- $e').join('\n'));
    }
    return sb.toString().trim();
  }

  static Future<String> buildSystemPrompt({
    required AiCompanionConfig config,
    String? danmakuSummaryOverride,
    bool includeJsonProtocol = true,
  }) async {
    final sb = StringBuffer();
    sb.writeln(config.systemPrompt.trim());
    if (config.glossary.trim().isNotEmpty) {
      sb.writeln('\n【专有名词/词表】\n${config.glossary.trim()}');
    }

    if (includeJsonProtocol) {
      sb.writeln('''

【严格输出格式】
你必须只输出一个合法的 JSON 对象，不要包含多余解释文字，格式如下：
{
  "reply": "给用户展示的简短自然口语回复",
  "mood": "idle | laugh | shock | smug",
  "action": "none | search_video | search_live | open_live | open_video | open_user | go_home",
  "params": {
    "keyword": "搜索关键词（可选）",
    "room_id": "纯数字直播间号（仅在下方关注列表或用户明确提供时填写，严禁编造）",
    "bvid": "视频BV号（仅在已知时填写，严禁编造）",
      "mid": "UP主数字UID（仅在已知时填写，严禁编造）"
  }
}
若不需要跳转页面，action 必须为 "none"。mood 请根据回复语气和视频/直播吐槽内容自主返回情绪动作：爆笑/开心用 "laugh"，震惊/离谱用 "shock"，得意/调侃/坏笑用 "smug"，普通平淡用 "idle"。''');
    }

    final page = AiPageContextTracker.current.value;
    sb.writeln('\n【当前页面实时状态】');
    if (page == null) {
      sb.writeln('用户当前在普通浏览页（未打开具体视频或直播间）。');
    } else if (page.kind == AiPageKind.live) {
      sb.writeln('页面类型：正在观看直播间');
      if (page.roomId != null) sb.writeln('房间号：${page.roomId}');
      if (page.author.isNotEmpty) sb.writeln('主播：${page.author}');
      if (page.title.isNotEmpty) sb.writeln('标题：${page.title}');
    } else if (page.kind == AiPageKind.video) {
      sb.writeln('页面类型：正在观看视频');
      if (page.bvid != null) sb.writeln('BV号：${page.bvid}');
      if (page.author.isNotEmpty) sb.writeln('UP主：${page.author}');
      if (page.title.isNotEmpty) sb.writeln('标题：${page.title}');
      final sec = page.positionSecondsProvider?.call();
      if (sec != null && sec >= 0) {
        sb.writeln(
          '当前播放进度：${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}',
        );
      }
    }

    final liveFollows = await _getFollowedLiveList();
    if (liveFollows.isNotEmpty) {
      sb.writeln('\n【当前账号正在直播的关注列表（最多20个，仅可使用以下真实 room_id）】');
      for (final item in liveFollows) {
        final uname = item.uname ?? '';
        final rid = item.roomid?.toString() ?? '';
        final title = item.title ?? '';
        if (rid.isNotEmpty) {
          sb.writeln('- $uname | room_id=$rid | $title');
        }
      }
    }

    if (page != null && (page.kind == AiPageKind.live || page.kind == AiPageKind.video)) {
      final dmText = (danmakuSummaryOverride != null &&
              danmakuSummaryOverride.trim().isNotEmpty)
          ? danmakuSummaryOverride.trim()
          : compressDanmakuLocal(page.recentDanmakuProvider?.call() ?? const []);
      if (dmText.isNotEmpty) {
        sb.writeln('\n【最近 15~20 秒弹幕摘要】\n$dmText');
      }
    }

    return sb.toString();
  }
}
