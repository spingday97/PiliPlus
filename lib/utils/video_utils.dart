import 'dart:async' show Completer;
import 'dart:io' show HttpClient;
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/models/common/video/cdn_type.dart';
import 'package:PiliPlus/models/common/video/video_decode_type.dart';
import 'package:PiliPlus/models/video/play/url.dart'
    show AudioItem, VideoItem, FormatItem;
import 'package:PiliPlus/models_new/live/live_room_play_info/codec.dart';
import 'package:PiliPlus/utils/extension/iterable_ext.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;

abstract final class VideoUtils {
  static CDNService cdnService = Pref.defaultCDNService;
  static String? liveCdnUrl = Pref.liveCdnUrl;
  static bool disableAudioCDN = Pref.disableAudioCDN;

  static const _proxyTf = 'proxy-tf-all-ws.bilivideo.com';

  static final _mirrorRegex = RegExp(
    r'^https?://(?:upos-\w+-(?!302)\w+|(?:upos|proxy)-tf-[^/]+)\.(?:bilivideo|akamaized)\.(?:com|net)(?::\d{1,5})?/upgcxcode',
  );

  static final _mCdnTfRegex = RegExp(
    r'^https?://(?:(?:(?:\d{1,3}\.){3}\d{1,3}|[^/]+\.mcdn\.bilivideo\.(?:com|cn|net))(?:\:\d{1,5})?/v\d/resource)',
  );

  static String _normalizePort(Uri uri) {
    if (uri.hasPort && uri.port == 4483) {
      return uri.replace(scheme: 'https', port: 443).toString();
    }
    return uri.toString();
  }

  static String _replaceCdnHost(Uri uri, String? host) {
    return uri
        .replace(
          scheme: 'https',
          host: host,
          port: 443,
        )
        .toString();
  }

  static String getCdnUrl(
    Iterable<String> urls, {
    CDNService? defaultCDNService,
    bool isAudio = false,
  }) {
    defaultCDNService ??= cdnService;

    if (defaultCDNService == CDNService.baseUrl) {
      return urls.first;
    }

    if (defaultCDNService == CDNService.akamai &&
        !(isAudio && disableAudioCDN)) {
      // Akamai URLs have their own signature (e.g. hdnts). Replacing another
      // CDN's host preserves the wrong signature and results in HTTP 403.
      // Keep the API-provided URL intact, including its encoded query string.
      return urls.firstWhere(
        (url) => Uri.tryParse(url)?.host == CDNService.akamai.host,
        orElse: () => urls.first,
      );
    }

    String? mcdnTf;
    String? mcdnUpgcxcode;

    String last = '';
    for (final url in urls) {
      last = url;
      if (_mirrorRegex.hasMatch(url)) {
        final uri = Uri.parse(url);
        if (uri.queryParameters['os'] == 'mcdn') {
          // upos-sz-mirrorcoso1.bilivideo.com os=mcdn
          mcdnUpgcxcode = url;
        } else {
          if (defaultCDNService == CDNService.backupUrl ||
              (isAudio && disableAudioCDN)) {
            return _normalizePort(uri);
          }
          return _replaceCdnHost(uri, defaultCDNService.host);
        }
      }

      if (_mCdnTfRegex.hasMatch(url)) {
        mcdnTf = url;
        continue;
      }

      // upos-\w*-302.* & bcache & mcdn host but upgcxcode path
      if (url.contains('/upgcxcode/')) {
        mcdnUpgcxcode = url;
        continue;
      }

      // may be deprecated
      if (url.contains('szbdyd.com')) {
        final uri = Uri.parse(url);
        final hostname =
            uri.queryParameters['xy_usource'] ?? defaultCDNService.host;
        return uri
            .replace(scheme: 'https', host: hostname, port: 443)
            .toString();
      }

      if (kDebugMode) {
        debugPrint('unknown cdn type: $url');
      }
    }

    return mcdnUpgcxcode == null
        ? mcdnTf == null
              ? last
              : Uri(
                  scheme: 'https',
                  host: _proxyTf,
                  queryParameters: {'url': mcdnTf},
                ).toString()
        : _replaceCdnHost(
            Uri.parse(mcdnUpgcxcode),
            defaultCDNService.host ?? CDNService.ali.host,
          );
  }

  static String? _cachedBestHost;
  static DateTime? _cachedBestHostAt;
  static const _probeCacheTtl = Duration(minutes: 15);

  static Future<String> resolveFastestCdnUrl(
    Iterable<String> urls, {
    CDNService? defaultCDNService,
    bool isAudio = false,
  }) async {
    final fallback = getCdnUrl(
      urls,
      defaultCDNService: defaultCDNService,
      isAudio: isAudio,
    );
    final effectiveCdn = defaultCDNService ?? cdnService;
    if (effectiveCdn != CDNService.baseUrl &&
        effectiveCdn != CDNService.backupUrl) {
      return fallback;
    }

    final candidates = <String>[];
    final seenHosts = <String>{};
    for (final u in urls) {
      final host = Uri.tryParse(u)?.host;
      if (host != null && host.isNotEmpty && seenHosts.add(host)) {
        candidates.add(u);
        if (candidates.length >= 3) break;
      }
    }
    if (candidates.length < 2) return fallback;

    final now = DateTime.now();
    if (_cachedBestHost != null &&
        _cachedBestHostAt != null &&
        now.difference(_cachedBestHostAt!) < _probeCacheTtl) {
      for (final u in candidates) {
        if (Uri.tryParse(u)?.host == _cachedBestHost) {
          return u;
        }
      }
    }

    final completer = Completer<String>();
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 500);
    int remaining = candidates.length;

    for (final url in candidates) {
      () async {
        try {
          final req = await client
              .headUrl(Uri.parse(url))
              .timeout(const Duration(milliseconds: 550));
          req.headers.set('Referer', 'https://www.bilibili.com');
          final res = await req.close().timeout(
            const Duration(milliseconds: 550),
          );
          await res.drain<void>().catchError((_) {});
          if (res.statusCode < 400 && !completer.isCompleted) {
            _cachedBestHost = Uri.tryParse(url)?.host;
            _cachedBestHostAt = DateTime.now();
            completer.complete(url);
          }
        } catch (_) {
        } finally {
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.complete(fallback);
          }
        }
      }();
    }

    try {
      return await completer.future.timeout(
        const Duration(milliseconds: 600),
        onTimeout: () => fallback,
      );
    } finally {
      client.close(force: true);
    }
  }

  static String getLiveCdnUrl(CodecItem e, {int index = 0}) {
    final urlInfo = e.urlInfo.getOrFirst(index);
    return (liveCdnUrl ?? urlInfo.host) + e.baseUrl + urlInfo.extra;
  }

  static VideoDecodeFormatType selectCodec(
    Iterable<String> codecs,
    List<VideoDecodeFormatType> preferCodecs,
  ) {
    if (preferCodecs.isNotEmpty) {
      int bestIndex = preferCodecs.length;
      for (final e in codecs) {
        for (int i = 0; i < bestIndex; i++) {
          if (preferCodecs[i].codes.any(e.startsWith)) {
            bestIndex = i;
            if (bestIndex == 0) {
              return preferCodecs[0];
            }
            break;
          }
        }
      }
      if (bestIndex < preferCodecs.length) {
        return preferCodecs[bestIndex];
      }
    }
    return VideoDecodeFormatType.fromString(codecs.first);
  }

  static int _findAvailableVideoQuality(
    List<VideoItem> videoList,
    List<int>? acceptQuality,
    int preferQuality,
  ) {
    final highestVideoQa = videoList.first.id;
    if (preferQuality >= highestVideoQa) {
      return highestVideoQa;
    }

    if (acceptQuality != null && acceptQuality.isNotEmpty) {
      return acceptQuality.findTargetMedia((e) => e, preferQuality);
    }

    return videoList.findTargetMedia((e) => e.id, preferQuality).quality.code;
  }

  static (
    int targetQuality,
    FormatItem targetFormat,
    VideoDecodeFormatType targetDecode,
    VideoItem targetVideo,
  )
  findTargetVideo(
    List<VideoItem> videoList,
    int preferQuality,
    List<int>? acceptQuality,
    List<FormatItem> supportFormats,
    List<VideoDecodeFormatType> preferCodecs,
  ) {
    assert(videoList.isNotEmpty);

    final targetQuality = _findAvailableVideoQuality(
      videoList,
      acceptQuality,
      preferQuality,
    );

    final targetFormat = supportFormats.firstWhere(
      (e) => e.quality == targetQuality,
      orElse: () => supportFormats.first,
    );

    final targetDecode = VideoUtils.selectCodec(
      targetFormat.codecs!,
      preferCodecs,
    );

    final targetQaVideoList = videoList
        .where((e) => e.id == targetQuality)
        .toList();

    final targetVideo = targetQaVideoList.firstWhere(
      (e) => targetDecode.codes.any(e.codecs!.startsWith),
      orElse: () => targetQaVideoList.first,
    );

    return (targetVideo.id, targetFormat, targetDecode, targetVideo);
  }

  static AudioItem findTargetAudio(
    List<AudioItem> audioList,
    int preferQuality,
  ) {
    assert(audioList.isNotEmpty);

    final preferredRank = AudioQuality.fromCode(preferQuality).rank;
    return audioList.findTargetMedia(
      (audio) => AudioQuality.fromCode(audio.id).rank,
      preferredRank,
    );
  }
}