import 'dart:async';
import 'dart:ui' as ui;
part of 'package:PiliPlus/pages/live_room/controller.dart';

mixin _LiveDMStreamMixin
    on
        GetxController,
        _LiveDMTrimMixin,
        _LiveSCMixin,
        _LiveDMMixin,
        _LiveBlockMixin {
  LiveMessageStream? _msgStream;
  LiveMessageStream? get msgStream => _msgStream;
  final List<String> unknownCmdLogs = <String>[];
  bool enableCmdCapture = false;
  final Map<String, int> _unknownCmdCounts = <String, int>{};
  static const Set<String> _ignoredNoisyCmds = {
    'SEND_GIFT',
    'COMBO_SEND',
    'ENTRY_EFFECT',
    'INTERACT_WORD',
    'LIKE_INFO_V3_UPDATE',
    'LIKE_INFO_V3_CLICK',
    'HOT_RANK_CHANGED',
    'HOT_RANK_CHANGED_V2',
    'STOP_LIVE_ROOM_LIST',
    'NOTICE_MSG',
    'ROOM_REAL_TIME_MESSAGE_UPDATE',
    'POPULAR_RANK_CHANGED',
    'AREA_RANK_CHANGED',
  };
            
  static final Map<String, ui.Image> _emoteImgCache = <String, ui.Image>{};
  static final Map<String, Future<ui.Image?>> _emotePending =
      <String, Future<ui.Image?>>{};

  static String _toHttps(String url) =>
      url.startsWith('http://') ? 'https://${url.substring(7)}' : url;

  Future<ui.Image?> _loadEmoteImage(String rawUrl) {
    final url = _toHttps(rawUrl);
    final cached = _emoteImgCache[url];
    if (cached != null) {
      return Future.value(cached);
    }
    return _emotePending[url] ??= () async {
      final completer = Completer<ui.Image?>();
      final stream = NetworkImage(url).resolve(ImageConfiguration.empty);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (info, _) {
          stream.removeListener(listener);
          final cloned = info.image.clone();
          if (_emoteImgCache.length >= 200) {
            final oldestKey = _emoteImgCache.keys.first;
            _emoteImgCache.remove(oldestKey)?.dispose();
          }
          _emoteImgCache[url] = cloned;
          if (!completer.isCompleted) {
            completer.complete(cloned);
          }
        },
        onError: (_, _) {
          stream.removeListener(listener);
          if (!completer.isCompleted) {
            completer.complete(null);
          }
        },
      );
      stream.addListener(listener);
      try {
        return await completer.future.timeout(
          const Duration(milliseconds: 1500),
          onTimeout: () {
            stream.removeListener(listener);
            return null;
          },
        );
      } finally {
        _emotePending.remove(url);
      }
    }();
  }

  late final headerKey = GlobalKey<TimeBatteryMixin>();
  late final RxString title = ''.obs;
  late final RxnString onlineCount = RxnString();
  late final RxnString watchedShow = RxnString();
  Widget get watchedWidget => Obx(() {
    if (watchedShow.value case final watchedShow?) {
      return Text(
        watchedShow,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.white,
        ),
      );
    }
    return const SizedBox.shrink();
  });

  void startLiveMsgStream() {
    if (messages.isEmpty) {
      prefetchDM();
      if (showSuperChat) getSuperChatMsg();
    }
    if (_msgStream != null) {
      return;
    }
    if (dmInfo != null) {
      initDm(dmInfo!);
      return;
    }
    LiveHttp.liveRoomGetDanmakuToken(roomId: roomId).then((res) {
      if (res case Success(:final response)) {
        initDm(dmInfo = response);
      }
    });
  }

  Future<void> initDm(LiveDmInfoData info) async {
    if (info.hostList.isEmpty) return;
    _msgStream =
        LiveMessageStream(
            streamToken: info.token,
            roomId: roomId,
            uid: Accounts.heartbeat.mid,
            servers: info.hostList
                .map((host) => 'wss://${host.host}:${host.wssPort}/sub')
                .toList(),
          )
          ..addEventListener(_danmakuListener)
          ..init();
  }

  final List<(dynamic, DanmakuContentItem<DanmakuExtra>?)> _dmBatchQueue = [];
  Timer? _dmBatchTimer;

  void addDm(dynamic msg, [DanmakuContentItem<DanmakuExtra>? item]) {
    _dmBatchQueue.add((msg, item));
    _dmBatchTimer ??= Timer(const Duration(milliseconds: 60), _flushDmBatch);
  }

  void _flushDmBatch() {
    _dmBatchTimer = null;
    if (_dmBatchQueue.isEmpty) return;
    final batch = List<(dynamic, DanmakuContentItem<DanmakuExtra>?)>.of(_dmBatchQueue);
    _dmBatchQueue.clear();
    _trimDm();

    final showDm = plPlayerController.showDanmaku;
    final showLiveDm = showDm && plPlayerController.enableShowLiveDanmaku.value;
    final shouldAutoScroll = showDm && autoScroll && !disableAutoScroll.value;

    final pendingMsgs = <dynamic>[];
    for (final (msg, item) in batch) {
      if (showLiveDm && item != null) {
        danmakuController?.addDanmaku(item);
      }
      pendingMsgs.add(msg);
    }

    if (shouldAutoScroll) {
      messages.addAll(pendingMsgs);
      scrollToBottom();
    } else {
      for (final m in pendingMsgs) {
        messages.addOnly(m);
      }
    }
  }

  @pragma('vm:notify-debugger-on-exception')
  Future<void> _danmakuListener(dynamic obj) async {
    try {
      switch (obj['cmd']) {
        case final String cmd when cmd.startsWith('DANMU_MSG'):
          final info = obj['info'];
          final first = info[0];
          final content = first[15];
          final user = content['user'];
          final uid = user['uid'] as int;
          final msg = info[1];
          if (isBlocked(msg, uid)) {
            return;
          }
          final Map<String, dynamic> extra = jsonDecode(content['extra']);
          final name = user['base']['name'];
          BaseEmote? uemote;
          if (first[13] case Map<String, dynamic> map) {
            uemote = BaseEmote.fromJson(map);
          }
          final rawEmots =
              (extra['emots'] ?? extra['emotes']) as Map<String, dynamic>?;
          final emots = rawEmots?.map(
            (k, v) => MapEntry(k, BaseEmote.fromJson(v)),
          );
          final checkInfo = info[9];
          final liveExtra = LiveDanmaku(
            id: extra['id_str'],
            mid: uid,
            dmType: extra['dm_type'],
            ts: checkInfo['ts'],
            ct: checkInfo['ct'],
          );
          Owner? reply;
          final replyMid = extra['reply_mid'];
          if (replyMid != null && replyMid != 0) {
            reply = Owner(
              mid: replyMid,
              name: extra['reply_uname'],
            );
          }

          dynamic danmakuEmoteImg;
          Map<String, dynamic>? danmakuEmotes;
          if (plPlayerController.showDanmaku &&
              plPlayerController.enableShowLiveDanmaku.value) {
            final directUrl = uemote?.url.isNotEmpty == true
                ? uemote!.url
                : emots?[msg]?.url;
            if (directUrl != null && directUrl.isNotEmpty) {
              danmakuEmoteImg =
                  _emoteImgCache[_toHttps(directUrl)] ??
                  await _loadEmoteImage(directUrl);
            } else if (emots != null && emots.isNotEmpty) {
              final entries = await Future.wait(
                emots.entries.map((e) async {
                  final img = e.value.url.isNotEmpty
                      ? (_emoteImgCache[_toHttps(e.value.url)] ??
                            await _loadEmoteImage(e.value.url))
                      : null;
                  return MapEntry(e.key, img);
                }),
              );
              final resolved = {
                for (final e in entries)
                  if (e.value != null) e.key: e.value,
              };
              if (resolved.isNotEmpty) {
                danmakuEmotes = resolved;
              }
            }
          }

          addDm(
            DanmakuMsg(
              name: name,
              text: msg,
              emots: emots,
              uemote: uemote,
              extra: liveExtra,
              reply: reply,
              medalInfo: GlobalData().showMedal
                  ? UinfoMedal.lightMedal(user['medal'])
                  : null,
            ),
            DanmakuContentItem(
              msg,
              color: DanmakuOptions.blockColorful
                  ? Colors.white
                  : DmUtils.decimalToColor(extra['color']),
              type: DmUtils.getPosition(extra['mode']),
              selfSend: isMainLogin && uid == mid,
              extra: liveExtra,
              emoteImage: danmakuEmoteImg,
              emotes: danmakuEmotes?.cast(),
            ),
          );
          break;
        case 'SUPER_CHAT_MESSAGE' when showSuperChat:
          final item = SuperChatItem.fromJson(obj['data'], roomId);
          superChatMsg.insert(0, item);
          addDm(item);
          if (!enableFSSC) return;
          if (Platform.isAndroid && AndroidHelper.isPipMode) return;
          if (plPlayerController.showDanmaku &&
              (isFullScreen || plPlayerController.isDesktopPip)) {
            fsSC.value = item.copyWith(
              endTime: math.min(
                item.endTime,
                DateTime.now().millisecondsSinceEpoch ~/ 1000 + 10,
              ),
            );
          }
          break;
        case 'WATCHED_CHANGE':
          watchedShow.value = obj['data']['text_large'];
          break;
        case 'ONLINE_RANK_COUNT':
          onlineCount.value = NumUtils.numFormat(obj['data']['count']);
          break;
        case 'ROOM_CHANGE':
          title.value = obj['data']['title'];
          break;
        case 'MESSAGEBOX_USER_MEDAL_CHANGE':
          if (kDebugMode) {
            debugPrint(Utils.jsonEncoder.convert(obj));
          }
          if (isMainLogin) {
            final json = obj['data']['uinfo_medal'];
            final updateRuid = json['ruid'];
            final medalRuid = medal.rawValue?.ruid;
            if (medalRuid == updateRuid ||
                (medalRuid == null && updateRuid == ruid)) {
              medal.value = .fromJson(json);
            }
          }
          break;
          default:
              final cmdStr = obj['cmd']?.toString() ?? 'NULL';
              if (enableCmdCapture && !_ignoredNoisyCmds.contains(cmdStr)) {
                  final count = _unknownCmdCounts[cmdStr] ?? 0;
            _unknownCmdCounts[cmdStr] = count + 1;
            final raw = Utils.jsonEncoder.convert(obj);
            final lower = raw.toLowerCase();
            final isInteresting = lower.contains('sub') ||
                lower.contains('caption') ||
                lower.contains('trans') ||
                lower.contains('voice') ||
                lower.contains('asr') ||
                lower.contains('ai');
            if (isInteresting || count < 2) {
              final snippet =
                  raw.length > 800 ? raw.substring(0, 800) : raw;
              unknownCmdLogs.add('[$cmdStr] $snippet');
              if (unknownCmdLogs.length > 80) {
                unknownCmdLogs.removeAt(0);
              }
            }
              }
      }
    } catch (e, s) {
      if (kDebugMode) {
        Utils.reportError(e, s);
      }
    }
  }

  void stopLiveMsgStream() {
    _msgStream?.close();
    _msgStream = null;
    _dmBatchTimer?.cancel();
    _dmBatchTimer = null;
    _dmBatchQueue.clear();
  }
}
