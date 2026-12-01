import 'package:PiliPlus/http/constants.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class LiveMedia3Player {
  LiveMedia3Player._() {
    _channel.setMethodCallHandler(_onMethodCall);
  }

  static final LiveMedia3Player instance = LiveMedia3Player._();

  static const MethodChannel _channel = MethodChannel('piliplus/live_media3');

  final RxnInt textureId = RxnInt();
  final RxInt videoWidth = 0.obs;
  final RxInt videoHeight = 0.obs;
  final RxBool isBuffering = false.obs;
  final RxBool isPlaying = false.obs;
  final RxnString errorMessage = RxnString();

  void Function(bool buffering, bool playing, bool ready)? onStateChanged;
  void Function(int width, int height)? onVideoSizeChanged;
  void Function(String message)? onError;

  Future<dynamic> _onMethodCall(MethodCall call) async {
    final args = call.arguments;
    switch (call.method) {
      case 'onStateChanged':
        if (args is Map) {
          final buffering = args['buffering'] == true;
          final playing = args['playing'] == true;
          final ready = args['ready'] == true;
          isBuffering.value = buffering;
          isPlaying.value = playing;
          onStateChanged?.call(buffering, playing, ready);
        }
        break;
      case 'onVideoSize':
        if (args is Map) {
          final w = (args['width'] as num?)?.toInt() ?? 0;
          final h = (args['height'] as num?)?.toInt() ?? 0;
          if (w > 0 && h > 0) {
            videoWidth.value = w;
            videoHeight.value = h;
            onVideoSizeChanged?.call(w, h);
          }
        }
        break;
      case 'onError':
        final msg = (args is Map ? args['message']?.toString() : null) ??
            'Media3 playback error';
        errorMessage.value = msg;
        onError?.call(msg);
        break;
    }
  }

  Future<int?> open(String url, {bool autoplay = true}) async {
    errorMessage.value = null;
    isBuffering.value = true;
    final texId = await _channel.invokeMethod<int>('open', {
      'url': url,
      'referer': HttpString.liveBaseUrl,
      'autoplay': autoplay,
    });
    textureId.value = texId;
    return texId;
  }

  Future<void> play() async {
    await _channel.invokeMethod<void>('play');
  }

  Future<void> pause() async {
    await _channel.invokeMethod<void>('pause');
  }

  Future<void> setVolume(double volume) async {
    await _channel.invokeMethod<void>('setVolume', {'volume': volume});
  }

  Future<void> dispose() async {
    onStateChanged = null;
    onVideoSizeChanged = null;
    onError = null;
    textureId.value = null;
    videoWidth.value = 0;
    videoHeight.value = 0;
    isBuffering.value = false;
    isPlaying.value = false;
    try {
      await _channel.invokeMethod<void>('dispose');
    } catch (_) {}
  }
}
