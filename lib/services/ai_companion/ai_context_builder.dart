import 'dart:typed_data';
import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/live/live_follow/item.dart';
import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:PiliPlus/services/ai_companion/pet_memory_store.dart';
import 'package:PiliPlus/services/ai_companion/watch_memory_recorder.dart';
import 'package:get/get.dart';

enum AiPageKind { general, live, video }

class AiActivePageContext {
  final AiPageKind kind;
  final String title, author, desc;
  final String? zone, roomId, bvid;
  final int Function()? positionSecondsProvider, durationSecondsProvider;
  final List<String> Function()? recentDanmakuProvider;
  final Future<String> Function()? subtitleTextProvider;
  final String? Function()? lowBitrateDashAudioProvider, lowBitrateDashVideoProvider;
  final Future<Uint8List?> Function()? captureFrame;
  final Future<void> Function()? onTripleAction;
  final List<String> Function()? topRepliesProvider;
  final Future<String?> Function()? switchNextCdnLine;

  const AiActivePageContext({
    required this.kind, this.title = '', this.author = '', this.desc = '', this.zone, this.roomId, this.bvid,
    this.positionSecondsProvider, this.durationSecondsProvider, this.recentDanmakuProvider,
    this.subtitleTextProvider, this.lowBitrateDashAudioProvider, this.lowBitrateDashVideoProvider,
    this.captureFrame, this.onTripleAction, this.topRepliesProvider, this.switchNextCdnLine,
  });
}

abstract final class AiPageContextTracker {
  static final Rxn<AiActivePageContext> current = Rxn<AiActivePageContext>();
  static void register(AiActivePageContext ctx) => current.value = ctx;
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
    if (_lastFollowFetch != null && now.difference(_lastFollowFetch!) < const Duration(seconds: 60) && _cachedLiveFollow.isNotEmpty) {
      return _cachedLiveFollow;
    }
    try {
      final res = await LiveHttp.liveFollow(1);
      if (res case Success(:final response)) {
        _cachedLiveFollow = (response.list ?? const <LiveFollowItem>[]).take(20).toList();
        _lastFollowFetch = now;
      }
    } catch (_) {}
    return _cachedLiveFollow;
  }

  static String compressDanmakuLocal(List<String> raw) {
    if (raw.isEmpty) return '';
    final freq = <String, int>{}; final unique = <String>[]; final seen = <String>{};
    for (final line in raw) {
      final t = line.trim(); if (t.isEmpty) continue;
      if (t.length <= 4) { freq[t] = (freq[t] ?? 0) + 1; }
      else if (seen.add(t)) { unique.add(t); }
      else { freq[t] = (freq[t] ?? 1) + 1; }
    }
    final sb = StringBuffer();
    final hot = freq.entries.where((e) => e.value >= 2).toList()..sort((a, b) => b.value.compareTo(a.value));
    if (hot.isNotEmpty) sb.writeln('高频弹幕：${hot.take(6).map((e) => '${e.key}×${e.value}').join(', ')}');
    final tail = unique.length > 18 ? unique.sublist(unique.length - 18) : unique;
    if (tail.isNotEmpty) sb.writeln(tail.map((e) => '- $e').join('\n'));
    return sb.toString().trim();
  }

  static Future<String> buildSystemPrompt({
    required AiCompanionConfig config,
    String? danmakuSummaryOverride,
    bool includeJsonProtocol = true,
    bool includeSubtitles = false,
    bool includeReplies = false,
  }) async {
    final sb = StringBuffer(config.systemPrompt.trim());
    if (config.glossary.trim().isNotEmpty) sb.writeln('\n\n【专有名词/词表】\n${config.glossary.trim()}');
    sb.writeln('\n\n【语音同音纠偏规则】\n若用户输入来自语音识别，可能存在同音错别字。仅当语境明显在找人、看播、搜索或讨论 B 站内容时，才结合词表与关注主播名按读音纠偏；日常普通动词或正常聊天表达（如“我学会了”）务必保持原意，切勿强行改写为主播名。');

    sb.writeln('\n\n【零瞎编铁律】\n1. 只能陈述从真实画面、原声、字幕、时间轴或实时弹幕中明确观测到的事实。\n2. 严禁仅凭标题或简介编造具体剧情；若数据还在缓冲未就绪，如实告知用户正在解析。\n3. 点播提及情节或总结重点时附上 [MM:SS] 格式时间戳（如 [03:25]），方便用户点击跳转。');

    if (includeJsonProtocol) {
      sb.writeln('\n【严格输出格式】\n仅输出合法 JSON：{"reply":"自然口语回复","mood":"idle|laugh|shock|smug","action":"none|search_video|search_live|open_live|open_video|open_user|go_home|seek_to|set_speed|toggle_danmaku|toggle_audio_only|triple|save_memory","params":{"keyword":"","room_id":"","bvid":"","mid":"","seconds":"","speed":"","enabled":"","fact":""}}。可选参数说明：seconds(进度跳转秒数)、speed(倍速数值)、enabled(弹幕开关true或false)、fact(要记住的事实)。严禁编造 room_id/bvid/mid；但当用户要求打开某人主页、直播间或视频而你不知道对应数字ID时，必须直接输出 open_user / open_live / open_video 并把人名或关键词填入 params.keyword（ID留空，客户端会自动静默搜索并直达，不要降级成 search_video）。');
    }

    final mem = PetMemoryStore.buildMemorySummary();
    if (mem.isNotEmpty) sb.writeln('\n【搭子的长期记忆（可自然玩梗）】\n$mem');

    final page = AiPageContextTracker.current.value;
    if (page != null && page.kind == AiPageKind.video) {
      sb.writeln('\n【当前视频信息】\n模式:${config.deepWatchMode ? "深度看片" : "极速模式"} | BV:${page.bvid ?? ""} | UP:${page.author} | 标题:${page.title}');
      if (page.desc.isNotEmpty) {
        sb.writeln('视频简介：${page.desc.length > 400 ? page.desc.substring(0, 400) : page.desc}');
      }
      if (includeSubtitles && page.subtitleTextProvider != null) {
        try {
          final sub = await page.subtitleTextProvider!.call();
          if (sub.trim().isNotEmpty) {
            sb.writeln('\n【视频原生字幕】\n${sub.length > 5200 ? sub.substring(0, 5200) : sub}');
          }
        } catch (_) {}
      }
      if (includeReplies && page.topRepliesProvider != null) {
        final reps = page.topRepliesProvider!.call();
        if (reps.isNotEmpty) {
          sb.writeln('\n【评论区热评节选（供避坑与勘误参考）】\n${reps.take(15).map((e) => '- $e').join('\n')}');
        }
      }
    } else if (page != null && page.kind == AiPageKind.live) {
      sb.writeln('\n【当前直播间】\n房间号:${page.roomId ?? ""} | 主播:${page.author} | 标题:${page.title}');
    }

    final follows = await _getFollowedLiveList();
    if (follows.isNotEmpty) {
      sb.writeln('\n【正在直播的关注列表（仅可使用以下真实 room_id）】');
      for (final f in follows) {
        if (f.roomid != null) sb.writeln('- ${f.uname ?? ""} | room_id=${f.roomid} | ${f.title ?? ""}');
      }
    }

    sb.writeln('\n【当前页面实时状态】');
    if (page == null) {
      sb.writeln('普通浏览页');
    } else if (page.kind == AiPageKind.live) {
      final dm = (danmakuSummaryOverride != null && danmakuSummaryOverride.trim().isNotEmpty)
          ? danmakuSummaryOverride.trim()
          : compressDanmakuLocal(page.recentDanmakuProvider?.call() ?? const []);
      if (dm.isNotEmpty) sb.writeln('【最近30秒直播弹幕】\n$dm');
      final roll = WatchMemoryRecorder.instance.buildLiveRollingContext();
      if (roll.isNotEmpty) sb.writeln('【近1分钟直播滚动记录】\n$roll');
    } else {
      final sec = page.positionSecondsProvider?.call() ?? 0;
      final dur = page.durationSecondsProvider?.call() ?? 0;
      sb.writeln('当前播放进度:${sec ~/ 60}:${(sec % 60).toString().padLeft(2, "0")}/${dur ~/ 60}:${(dur % 60).toString().padLeft(2, "0")}');
      final tl = WatchMemoryRecorder.instance.buildVodTimelineContext();
      if (tl.isNotEmpty) sb.writeln('【视频已看剧情时间轴】\n$tl');
    }
    return sb.toString();
  }
}
