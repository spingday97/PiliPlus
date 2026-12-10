import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

class FrameCaptureHelper {
  FrameCaptureHelper._();

  static const _channel = MethodChannel('piliplus/screen_capture');

  static Future<Uint8List?> capturePlayerOrScreen(
    Future<ui.Image?> Function()? mpvScreenshot,
  ) async {
    try {
      final img = await mpvScreenshot?.call();
      if (img != null) {
        try {
          final bytes = await _encodeResizedPng(img, maxSide: 960);
          if (bytes != null && bytes.isNotEmpty) {
            return bytes;
          }
        } finally {
          img.dispose();
        }
      }
    } catch (_) {}

    if (Platform.isAndroid) {
      try {
        final bytes = await _channel.invokeMethod<Uint8List>('captureWindow');
        if (bytes != null && bytes.isNotEmpty) {
          return bytes;
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<Uint8List?> _encodeResizedPng(
    ui.Image img, {
    int maxSide = 960,
  }) async {
    final w = img.width;
    final h = img.height;
    if (w <= maxSide && h <= maxSide) {
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    }
    final scale = maxSide / (w > h ? w : h);
    final tw = (w * scale).round().clamp(1, maxSide);
    final th = (h * scale).round().clamp(1, maxSide);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Rect.fromLTWH(0, 0, tw.toDouble(), th.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final resized = await picture.toImage(tw, th);
    try {
      final data = await resized.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      resized.dispose();
      picture.dispose();
    }
  }
}
