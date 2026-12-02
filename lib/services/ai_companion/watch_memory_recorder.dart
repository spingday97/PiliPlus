import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';

class WatchTimelineEntry {
  final int positionSec;
  final String note;
  const WatchTimelineEntry({required this.positionSec, required this.note});
  String get ts =>
      '${(positionSec ~/ 60).toString().padLeft(2, '0')}:${(positionSec % 60).toString().padLeft(2, '0')}';
}

class WatchMemoryRecorder {
  WatchMemoryRecorder._();
  static final instance = WatchMemoryRecorder._();
  static const maxMediaBytes = 20 * 1024 * 1024;
  static final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 25),
      responseType: ResponseType.bytes,
    ),
  );
  static final _posRe = RegExp(r'(硬核|泪目|封神|下次一定|牛逼|神作|三连|太强了|好活)');

  final List<WatchTimelineEntry> _vod = [];
  final List<({DateTime at, String text})> _live = [];
  Uint8List? lastSampledFrame;
  Timer? _vodTimer, _liveTimer;
  int _lastDm = 0;
  int _stallHits = 0;
  DateTime? _lastBurst;
  DateTime? _lastStallPrompt;
  final Set<String> _tripled = {};

  void startVod({
    required String bvid,
    required int Function() posFn,
    required int Function() durFn,
    List<String> Function()? dmFn,
    Future<Uint8List?> Function()? frameFn,
    void Function()? onSuggestTriple,
  }) {
    stop();
    _vodTimer = Timer.periodic(const Duration(seconds: 9), (_) async {
      final pos = posFn(), dur = durFn(), dm = dmFn?.call() ?? const <String>[];
      _vod.add(
        WatchTimelineEntry(
          positionSec: pos,
          note: dm.isEmpty ? '画面正常播放' : '弹幕：${dm.take(4).join(' / ')}',
        ),
      );
      if (_vod.length > 30) _vod.removeAt(0);
      if (dur > 30 && pos / dur >= 0.75 && !_tripled.contains(bvid)) {
        if (dm.any((e) => _posRe.hasMatch(e)) || dur >= 180) {
          _tripled.add(bvid);
          onSuggestTriple?.call();
        }
      }
    });
  }

  void startLive({
    required List<String> Function() dmFn,
    Future<Uint8List?> Function()? frameFn,
    void Function(String, List<String>)? onLiveHighlight,
    bool Function()? isBufferingFn,
    void Function()? onSuggestSwitchLine,
  }) {
    stop();
    _lastDm = dmFn().length;
    _liveTimer = Timer.periodic(const Duration(seconds: 7), (_) async {
      final now = DateTime.now(), dm = dmFn(), delta = dm.length - _lastDm;
      _lastDm = dm.length;
      if (isBufferingFn != null && isBufferingFn()) {
        _stallHits++;
      } else {
        _stallHits = 0;
      }
      if (_stallHits >= 2 &&
          (_lastStallPrompt == null ||
              now.difference(_lastStallPrompt!) >= const Duration(seconds: 60))) {
        _lastStallPrompt = now;
        _stallHits = 0;
        onSuggestSwitchLine?.call();
      }
      final recent = dm.length > 25 ? dm.sublist(dm.length - 25) : dm;
      _live.add(
        (
          at: now,
          text: recent.isEmpty
              ? '直播采样正常'
              : '7秒+$delta条弹幕：${recent.take(5).join(' / ')}'
        ),
      );
      _live.removeWhere((e) => now.difference(e.at) > const Duration(seconds: 60));
      if ((_lastBurst == null ||
              now.difference(_lastBurst!) >= const Duration(seconds: 45)) &&
          delta >= 12 &&
          recent.isNotEmpty) {
        _lastBurst = now;
        onLiveHighlight?.call('弹幕密度突增（7秒+$delta条）', recent);
      }
    });
  }

  Future<Uint8List?> fetchLowBitrateMediaBytes(
    String? url, {
    int maxBytes = maxMediaBytes,
  }) async {
    if (url == null || url.trim().isEmpty) return null;
    try {
      const headers = {
        'Referer': 'https://www.bilibili.com',
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36',
      };
      try {
        final head = await _dio.head<void>(url, options: Options(headers: headers));
        final len = int.tryParse(head.headers.value('content-length') ?? '');
        if (len != null && len > maxBytes) return null;
      } catch (_) {}
      final r = await _dio.get<List<int>>(url, options: Options(headers: headers));
      final d = r.data;
      if (d == null || d.isEmpty || d.length > maxBytes) return null;
      return Uint8List.fromList(d);
    } catch (_) {
      return null;
    }
  }

  String buildVodTimelineContext() =>
      _vod.map((e) => '[${e.ts}] ${e.note}').join('\n');
  String buildLiveRollingContext() =>
      _live.map((e) => '- ${e.text}').join('\n');

  void stop() {
    _vodTimer?.cancel();
    _vodTimer = null;
    _liveTimer?.cancel();
    _liveTimer = null;
    _vod.clear();
    _live.clear();
    lastSampledFrame = null;
    _lastDm = 0;
    _stallHits = 0;
  }
}
