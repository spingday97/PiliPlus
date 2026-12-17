import 'dart:io' show File, Platform;

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/browser_ua.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

abstract final class Update {
  static const MethodChannel _channel = MethodChannel('piliplus/install');
  static Future<void> cleanUpOldApk() async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/PiliPlus_update.apk');
      if (file.existsSync()) {
        await file.delete();
      }
    } catch (_) {}
  }

  static const List<String> _githubMirrors = [
    'https' '://' 'ghfast.top/',
    'https' '://' 'gh-proxy.com/',
    'https' '://' 'ghproxy.net/',
    'https' '://' 'gh.llkk.cc/',
    '',
  ];

  static final Dio _probeDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(milliseconds: 3500),
      receiveTimeout: const Duration(milliseconds: 3500),
      followRedirects: true,
      headers: {'user-agent': BrowserUa.mob},
    ),
  );

  static String _formatMirrorLabel(String prefix) {
    if (prefix.isEmpty) return '直连 GitHub';
    final uri = Uri.tryParse(prefix);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host;
    }
    return prefix
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceAll('/', '');
  }

  static String _formatSpeed(double bytesPerSec) {
    if (bytesPerSec <= 0) return '0 KB/s';
    if (bytesPerSec >= 1024 * 1024) {
      return '${(bytesPerSec / (1024 * 1024)).toStringAsFixed(1)} MB/s';
    }
    return '${(bytesPerSec / 1024).toStringAsFixed(0)} KB/s';
  }

  static String _cleanChangelogMarkdown(String raw) {
    return raw
        .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
        .replaceAll('**', '')
        .replaceAll('`', '')
        .trim();
  }

  static Future<List<String>> _rankMirrors(String targetUrl) async {
    final results = await Future.wait(
      _githubMirrors.map((prefix) async {
        final reqUrl = prefix.isEmpty ? targetUrl : '$prefix$targetUrl';
        final sw = Stopwatch()..start();
        try {
          final resp = await _probeDio.get<List<int>>(
            reqUrl,
            options: Options(
              responseType: ResponseType.bytes,
              headers: const {'Range': 'bytes=0-524287'},
              sendTimeout: const Duration(milliseconds: 3500),
              receiveTimeout: const Duration(milliseconds: 3500),
              validateStatus: (s) => s != null && s < 400,
            ),
          );
          final bytes = resp.data?.length ?? 0;
          final ms = sw.elapsedMilliseconds;
          if (resp.statusCode != null && resp.statusCode! < 400 && bytes > 0) {
            final speed = bytes * 1000.0 / (ms > 0 ? ms : 1);
            return (prefix, speed);
          }
        } catch (_) {}
        return (prefix, -1.0);
      }),
    );
    results.sort((a, b) => b.$2.compareTo(a.$2));
    return results.map((e) => e.$1).toList();
  }

  static Future<String?> _getWithMirrors(String targetUrl) async {
    final ranked = await _rankMirrors(targetUrl);
    for (final prefix in ranked) {
      try {
        final reqUrl = prefix.isEmpty ? targetUrl : '$prefix$targetUrl';
        final resp = await _atomDio.get<String>(reqUrl);
        if (resp.statusCode == 200 && (resp.data?.isNotEmpty ?? false)) {
          return resp.data;
        }
      } catch (_) {}
    }
    return null;
  }

  static final Dio _atomDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 15),
      followRedirects: true,
      headers: {'user-agent': BrowserUa.mob},
    ),
  );

  static Future<Map<String, dynamic>?> _fetchLatestFromGitHubAtom() async {
    final dio = _atomDio;

    String? latestTag;
    try {
      final latestResp = await dio.head<void>(
        '${Constants.sourceCodeUrl}/releases/latest',
        options: Options(
          followRedirects: false,
          validateStatus: (s) => s != null && s < 400,
        ),
      );
      final loc =
          latestResp.headers.value('location') ?? latestResp.realUri.toString();
      final segs = Uri.tryParse(loc)?.pathSegments ?? const <String>[];
      if (segs.isNotEmpty) {
        final candidate = segs.last.trim();
        if (candidate.isNotEmpty &&
            candidate != 'latest' &&
            candidate != 'releases') {
          latestTag = candidate;
        }
      }
    } catch (_) {}

    final xml =
        await _getWithMirrors('${Constants.sourceCodeUrl}/releases.atom') ?? '';
    final entryMatches = RegExp(
      r'<entry>([\s\S]*?)</entry>',
    ).allMatches(xml);

    String? chosenEntry;
    String? tagName;
    String? createdAt;
    DateTime? bestTime;

    for (final m in entryMatches) {
      final entry = m.group(1)!;
      final tagMatch = RegExp(
        r'/releases/tag/([^"\s<]+)',
      ).firstMatch(entry);
      final t = tagMatch?.group(1);
      if (t == null || t.isEmpty) continue;
      final updatedMatch = RegExp(
        r'<updated>([^<]+)</updated>',
      ).firstMatch(entry);
      final uStr = updatedMatch?.group(1);

      if (latestTag != null && t == latestTag) {
        chosenEntry = entry;
        tagName = t;
        createdAt = uStr ?? DateTime.now().toUtc().toIso8601String();
        break;
      }
      if (t.startsWith('backup-')) continue;
      final dt = uStr != null ? DateTime.tryParse(uStr) : null;
      if (chosenEntry == null ||
          (dt != null && (bestTime == null || dt.isAfter(bestTime)))) {
        chosenEntry = entry;
        tagName = t;
        createdAt = uStr ?? DateTime.now().toUtc().toIso8601String();
        bestTime = dt;
      }
    }

    if (chosenEntry == null || tagName == null || tagName.isEmpty) return null;
    final entry = chosenEntry;
    createdAt ??= DateTime.now().toUtc().toIso8601String();

    var bodyText = '';
    final contentMatch = RegExp(
      r'<content[^>]*>([\s\S]*?)</content>',
    ).firstMatch(entry);
    if (contentMatch != null) {
      bodyText = contentMatch
          .group(1)!
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&amp;', '&')
          .replaceAll('&quot;', '"')
          .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'<[^>]+>'), '')
          .trim();
    }

    final assets = <Map<String, String>>[];
    try {
      final html =
          await _getWithMirrors(
            '${Constants.sourceCodeUrl}/releases/expanded_assets/$tagName',
          ) ??
          '';
      final hrefRe = RegExp(r'href="([^"]*?/releases/download/[^"]+)"');
      for (final m in hrefRe.allMatches(html)) {
        final rawHref = m.group(1)!;
        final fullUrl = rawHref.startsWith('http')
            ? rawHref
            : 'https://github.com$rawHref';
        final fileName = fullUrl.split('/').last.split('?').first;
        assets.add({'name': fileName, 'browser_download_url': fullUrl});
      }
    } catch (_) {}

    return {
      'tag_name': tagName,
      'created_at': createdAt,
      'body': bodyText.isEmpty ? '发现新版本 $tagName' : bodyText,
      'assets': assets,
    };
  }

  static Future<void> checkUpdate([bool isAuto = true]) async {
    if (kDebugMode) return;
    SmartDialog.dismiss();
    try {
      Map? data;
      try {
        final res = await Request().get(
          '${Api.latestApp}/latest',
          options: Options(
            headers: {
              'user-agent': BrowserUa.mob,
              'accept': 'application/vnd.github+json',
            },
            extra: {'account': const NoAccount()},
          ),
        );
        if (res.data is Map &&
            res.data['tag_name'] != null &&
            res.data['created_at'] != null) {
          data = res.data as Map;
        }
      } catch (_) {}

      data ??= await _fetchLatestFromGitHubAtom();

      if (data == null || data.isEmpty || data['created_at'] == null) {
        if (!isAuto) {
          SmartDialog.showToast('检查更新失败，未获取到版本信息，请检查网络');
        }
        return;
      }
      final int latest =
          DateTime.parse(
            data['created_at'].toString(),
          ).millisecondsSinceEpoch ~/
          1000;
      if (BuildConfig.buildTime + 1800 >= latest) {
        if (!isAuto) {
          SmartDialog.showToast('已是最新版本');
        }
      } else {
        _showUpdateDialog(data, isAuto: isAuto);
      }
    } catch (e) {
      if (!isAuto) {
        SmartDialog.showToast('检查更新失败，请检查网络');
      }
      if (kDebugMode) debugPrint('failed to check update: $e');
    }
  }

  static void _showUpdateDialog(Map data, {required bool isAuto}) {
    bool isDownloading = false;
    bool downloadDone = false;
    double progress = 0;
    int receivedBytes = 0;
    int totalBytes = 0;
    double speedBytesPerSec = 0;
    String currentMirrorLabel = '';
    String? downloadedPath;
    CancelToken? cancelToken;

    SmartDialog.show(
      animationType: SmartAnimationType.centerFade_otherSlide,
      backType: SmartBackType.normal,
      builder: (context) {
        final colorScheme = ColorScheme.of(context);
        return StatefulBuilder(
          builder: (context, setState) {
            Future<void> installDownloaded() async {
              if (downloadedPath == null) return;
              try {
                final res = await _channel.invokeMethod('installApk', {
                  'filePath': downloadedPath,
                });
                if (res == false) {
                  SmartDialog.showToast('请先允许安装未知应用权限，授权后再点「立即安装」');
                } else {
                  SmartDialog.dismiss();
                }
              } catch (e) {
                SmartDialog.showToast('拉起安装失败，请尝试浏览器下载');
              }
            }

            Future<void> cleanupParts(String savePath) async {
              for (int i = 0; i < 4; i++) {
                final part = File('$savePath.part$i');
                if (part.existsSync()) {
                  try {
                    part.deleteSync();
                  } catch (_) {}
                }
              }
            }

            Future<void> startInAppDownload() async {
              final url = await _resolveDownloadUrl(data);
              if (url == null) {
                PageUtils.launchURL(
                  '${Constants.sourceCodeUrl}/releases/latest',
                );
                SmartDialog.dismiss();
                return;
              }
              final dir = await getTemporaryDirectory();
              final savePath = '${dir.path}/PiliPlus_update.apk';
              final file = File(savePath);
              if (file.existsSync()) {
                file.deleteSync();
              }
              await cleanupParts(savePath);
              cancelToken = CancelToken();
              setState(() {
                isDownloading = true;
                downloadDone = false;
                progress = 0;
                receivedBytes = 0;
                totalBytes = 0;
                speedBytesPerSec = 0;
                currentMirrorLabel = '测速中';
                downloadedPath = null;
              });
              var downloaded = false;
              var cancelled = false;
              final rankedMirrors = await _rankMirrors(url);
              for (int idx = 0; idx < rankedMirrors.length; idx++) {
                if (cancelToken?.isCancelled == true) {
                  cancelled = true;
                  break;
                }
                final prefix = rankedMirrors[idx];
                final hasNext = idx + 1 < rankedMirrors.length;
                final dlUrl = prefix.isEmpty ? url : '$prefix$url';
                setState(() {
                  currentMirrorLabel = _formatMirrorLabel(prefix);
                  speedBytesPerSec = 0;
                });
                final attemptToken = CancelToken();
                cancelToken?.whenCancel.then((_) {
                  if (!attemptToken.isCancelled) attemptToken.cancel('user');
                });
                final dlDio = Dio(
                  BaseOptions(
                    followRedirects: true,
                    connectTimeout: const Duration(seconds: 8),
                    receiveTimeout: const Duration(seconds: 15),
                    headers: {'user-agent': BrowserUa.mob},
                  ),
                );
                final sw = Stopwatch()..start();
                var lastUiMs = 0;
                var lastSpeedMs = 0;
                var lastSpeedBytes = 0;
                try {
                  if (file.existsSync()) file.deleteSync();
                  await cleanupParts(savePath);

                  int rangeTotal = 0;
                  bool supportsRange206 = false;
                  try {
                    final probeResp = await dlDio.get<List<int>>(
                      dlUrl,
                      cancelToken: attemptToken,
                      options: Options(
                        responseType: ResponseType.bytes,
                        headers: const {'Range': 'bytes=0-0'},
                        validateStatus: (s) => s != null && s < 400,
                      ),
                    );
                    if (probeResp.statusCode == 206) {
                      final cr =
                          probeResp.headers.value('content-range') ?? '';
                      final slashIdx = cr.lastIndexOf('/');
                      if (slashIdx != -1) {
                        rangeTotal =
                            int.tryParse(cr.substring(slashIdx + 1).trim()) ??
                            0;
                        if (rangeTotal >= 4 * 1024 * 1024) {
                          supportsRange206 = true;
                        }
                      }
                    }
                  } on DioException catch (e) {
                    if (cancelToken?.isCancelled == true ||
                        e.error == 'user') {
                      cancelled = true;
                      break;
                    }
                  } catch (_) {}

                  if (supportsRange206) {
                    final partReceived = List<int>.filled(4, 0);
                    final chunkSize = (rangeTotal / 4).ceil();
                    await Future.wait(
                      List.generate(4, (partIdx) {
                        final start = partIdx * chunkSize;
                        final end = partIdx == 3
                            ? rangeTotal - 1
                            : (partIdx + 1) * chunkSize - 1;
                        return dlDio.download(
                          dlUrl,
                          '$savePath.part$partIdx',
                          cancelToken: attemptToken,
                          options: Options(
                            headers: {'Range': 'bytes=$start-$end'},
                          ),
                          onReceiveProgress: (rec, _) {
                            if (cancelToken?.isCancelled == true ||
                                attemptToken.isCancelled) {
                              return;
                            }
                            partReceived[partIdx] = rec;
                            final totalRec = partReceived.fold<int>(
                              0,
                              (a, b) => a + b,
                            );
                            final nowMs = sw.elapsedMilliseconds;
                            final avgSpeed = nowMs > 0
                                ? totalRec * 1000.0 / nowMs
                                : 0.0;
                            if (hasNext &&
                                nowMs >= 3500 &&
                                avgSpeed < 250 * 1024) {
                              attemptToken.cancel('slow');
                              return;
                            }
                            if (nowMs - lastUiMs >= 120 ||
                                totalRec >= rangeTotal) {
                              double currentSpeed = speedBytesPerSec;
                              if (nowMs - lastSpeedMs >= 500) {
                                final dt = nowMs - lastSpeedMs;
                                final db = totalRec - lastSpeedBytes;
                                if (dt > 0 && db >= 0) {
                                  currentSpeed = db * 1000.0 / dt;
                                }
                                lastSpeedMs = nowMs;
                                lastSpeedBytes = totalRec;
                              } else if (currentSpeed <= 0) {
                                currentSpeed = avgSpeed;
                              }
                              lastUiMs = nowMs;
                              setState(() {
                                receivedBytes = totalRec;
                                totalBytes = rangeTotal;
                                progress = rangeTotal > 0
                                    ? (totalRec / rangeTotal).clamp(0.0, 1.0)
                                    : 0;
                                speedBytesPerSec = currentSpeed;
                              });
                            }
                          },
                        );
                      }),
                    );
                    final sink = file.openWrite();
                    try {
                      for (int i = 0; i < 4; i++) {
                        final partFile = File('$savePath.part$i');
                        await sink.addStream(partFile.openRead());
                        if (partFile.existsSync()) {
                          await partFile.delete();
                        }
                      }
                    } finally {
                      await sink.close();
                    }
                    downloaded = true;
                    break;
                  } else {
                    await dlDio.download(
                      dlUrl,
                      savePath,
                      cancelToken: attemptToken,
                      onReceiveProgress: (received, total) {
                        if (cancelToken?.isCancelled == true ||
                            attemptToken.isCancelled) {
                          return;
                        }
                        final nowMs = sw.elapsedMilliseconds;
                        final avgSpeed = nowMs > 0
                            ? received * 1000.0 / nowMs
                            : 0.0;
                        if (hasNext &&
                            nowMs >= 3500 &&
                            avgSpeed < 250 * 1024) {
                          attemptToken.cancel('slow');
                          return;
                        }
                        if (nowMs - lastUiMs >= 120 ||
                            (total > 0 && received >= total)) {
                          double currentSpeed = speedBytesPerSec;
                          if (nowMs - lastSpeedMs >= 500) {
                            final dt = nowMs - lastSpeedMs;
                            final db = received - lastSpeedBytes;
                            if (dt > 0 && db >= 0) {
                              currentSpeed = db * 1000.0 / dt;
                            }
                            lastSpeedMs = nowMs;
                            lastSpeedBytes = received;
                          } else if (currentSpeed <= 0) {
                            currentSpeed = avgSpeed;
                          }
                          lastUiMs = nowMs;
                          setState(() {
                            receivedBytes = received;
                            totalBytes = total;
                            progress = total > 0 ? received / total : 0;
                            speedBytesPerSec = currentSpeed;
                          });
                        }
                      },
                    );
                    downloaded = true;
                    break;
                  }
                } on DioException catch (e) {
                  await cleanupParts(savePath);
                  if (cancelToken?.isCancelled == true || e.error == 'user') {
                    cancelled = true;
                    break;
                  }
                } catch (_) {
                  await cleanupParts(savePath);
                }
              }
              if (cancelled) {
                await cleanupParts(savePath);
                setState(() {
                  isDownloading = false;
                  progress = 0;
                  speedBytesPerSec = 0;
                });
              } else if (downloaded) {
                setState(() {
                  isDownloading = false;
                  downloadDone = true;
                  progress = 1;
                  speedBytesPerSec = 0;
                  downloadedPath = savePath;
                });
                await installDownloaded();
              } else {
                await cleanupParts(savePath);
                setState(() {
                  isDownloading = false;
                  speedBytesPerSec = 0;
                });
                SmartDialog.showToast('下载失败，可改用浏览器下载');
              }
            }

            String formatMb(int bytes) =>
                (bytes / (1024 * 1024)).toStringAsFixed(1);

            Widget downloadBtn(String text, {String? ext}) => TextButton(
              onPressed: () => onDownload(data, ext: ext),
              child: Text(text),
            );

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Row(
                children: [
                  Icon(
                    Icons.rocket_launch_rounded,
                    size: 22,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '发现新版本 ${data['tag_name'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '更新内容：',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _cleanChangelogMarkdown('${data['body'] ?? ''}'),
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                      TextButton(
                        onPressed: () => PageUtils.launchURL(
                          '${Constants.sourceCodeUrl}/commits/main',
                        ),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text(
                          '查看完整更新记录',
                          style: TextStyle(color: colorScheme.primary),
                        ),
                      ),
                      if (isDownloading || downloadDone) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer.withValues(
                              alpha: 0.35,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      downloadDone
                                          ? '安装包已就绪'
                                          : '正在下载（${currentMirrorLabel.isEmpty ? '测速中' : currentMirrorLabel}）... ${(progress * 100).toStringAsFixed(0)}%',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  if (totalBytes > 0)
                                    Text(
                                      '${formatMb(receivedBytes)} / ${formatMb(totalBytes)} MB${!downloadDone && speedBytesPerSec > 0 ? ' · ${_formatSpeed(speedBytesPerSec)}' : ''}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: downloadDone
                                      ? 1
                                      : (totalBytes > 0 ? progress : null),
                                  minHeight: 6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                if (isAuto && !isDownloading)
                  TextButton(
                    onPressed: () {
                      SmartDialog.dismiss();
                      GStorage.setting.put(SettingBoxKey.autoUpdate, false);
                    },
                    child: Text(
                      '不再提醒',
                      style: TextStyle(color: colorScheme.outline),
                    ),
                  ),
                TextButton(
                  onPressed: () {
                    cancelToken?.cancel();
                    SmartDialog.dismiss();
                  },
                  child: Text(
                    '取消',
                    style: TextStyle(color: colorScheme.outline),
                  ),
                ),
                if (Platform.isAndroid) ...[
                  TextButton(
                    onPressed: () => onDownload(data),
                    child: const Text('浏览器下载'),
                  ),
                  if (!isDownloading)
                    FilledButton(
                      onPressed:
                          downloadDone ? installDownloaded : startInAppDownload,
                      child: Text(downloadDone ? '立即安装' : '立即更新'),
                    ),
                ] else if (Platform.isWindows) ...[
                  downloadBtn('zip', ext: 'zip'),
                  downloadBtn('exe', ext: 'exe'),
                ] else if (Platform.isLinux) ...[
                  downloadBtn('rpm', ext: 'rpm'),
                  downloadBtn('deb', ext: 'deb'),
                  downloadBtn('targz', ext: 'tar.gz'),
                ] else
                  downloadBtn('Github'),
              ],
            );
          },
        );
      },
    );
  }

  static Future<String?> _resolveDownloadUrl(
    Map data, {
    String? ext,
  }) async {
    final assets = data['assets'];
    if (assets is! List || assets.isEmpty) return null;
    final String plat = Platform.isAndroid
        ? (await DeviceInfoPlugin().androidInfo).supportedAbis.first
        : Platform.operatingSystem;
    for (final item in assets) {
      if (item is Map) {
        final String name = item['name']?.toString() ?? '';
        if (name.contains(plat) &&
            (ext == null || ext.isEmpty || name.endsWith(ext))) {
          return item['browser_download_url']?.toString();
        }
      }
    }
    return null;
  }

  static Future<void> onDownload(Map data, {String? ext}) async {
    SmartDialog.dismiss();
    try {
      final url = await _resolveDownloadUrl(data, ext: ext);
      if (url != null) {
        PageUtils.launchURL(url);
        return;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('download error: $e');
    }
    PageUtils.launchURL('${Constants.sourceCodeUrl}/releases/latest');
  }
}
