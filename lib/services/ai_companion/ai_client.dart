import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;

import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:dio/dio.dart';

String _encodeBase64Isolate(Uint8List bytes) => base64Encode(bytes);

class AiTurn {
  final String role; // 'user' or 'assistant'
  final String content;

  const AiTurn({required this.role, required this.content});
}

class AiDanmakuSummaryResult {
  final bool isHighlight;
  final String summary;

  const AiDanmakuSummaryResult({
    required this.isHighlight,
    required this.summary,
  });
}

class AiFriendlyException implements Exception {
  final String message;

  const AiFriendlyException(this.message);

  @override
  String toString() => message;
}

class AiCompanionClient {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
      sendTimeout: const Duration(seconds: 8),
    ),
  );

  static final Dio _videoDio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 12), receiveTimeout: const Duration(seconds: 45), sendTimeout: const Duration(seconds: 35)));

  static final Dio _visionDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 25),
      sendTimeout: const Duration(seconds: 15),
    ),
  );

  static CancelToken? _activeChatCancelToken;
  static CancelToken? _activeVisionCancelToken;

  static String _endpointUrl(String baseUrl) {
    final clean = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.endsWith('/chat/completions')) return clean;
    return '$clean/chat/completions';
  }

  static bool _isVolcengineArk(AiEndpointConfig endpoint) {
    final url = endpoint.baseUrl.toLowerCase();
    final model = endpoint.model.toLowerCase();
    return url.contains('volces' '.com') ||
        model.contains('doubao-seed') ||
        model.contains('ep-');
  }

  static bool _shouldFallback(Object error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.cancel) {
        return false;
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.connectionError) {
        return true;
      }
      final code = error.response?.statusCode ?? 0;
      if (code == 429 ||
          code == 500 ||
          code == 502 ||
          code == 503 ||
          code == 504 ||
          (code >= 500 && code < 600)) {
        return true;
      }
    }
    return false;
  }

  static AiFriendlyException _toFriendlyError(
    Object error, {
    bool triedFallback = false,
  }) {
    if (error is AiFriendlyException) return error;
    final prefix = triedFallback ? '主力与兜底模型均不可用：' : '';
    if (error is DioException) {
      if (error.type == DioExceptionType.cancel) {
        return const AiFriendlyException('已取消上一条未完成的请求');
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return AiFriendlyException('$prefix请求超时，请稍后再试');
      }
      if (error.type == DioExceptionType.connectionError) {
        return AiFriendlyException('$prefix网络连接失败，请检查网络或代理设置');
      }
      final code = error.response?.statusCode;
      if (code == 429) {
        return AiFriendlyException(
          triedFallback
              ? '主力与兜底接口当前均限流或今日额度已用完，请稍后再试 [429]'
              : '接口当前限流或今日额度已用完，请稍后再试 [429]',
        );
      }
      if (code == 401 || code == 403) {
        return AiFriendlyException('${prefix}API Key 无效或无权访问该模型 [$code]');
      }
      if (code == 404) {
        return AiFriendlyException('$prefix接口地址或模型名不存在，请检查设置 [404]');
      }
      if (code != null && code >= 500 && code < 600) {
        return AiFriendlyException('$prefix模型服务暂时繁忙，请稍后再试 [$code]');
      }
      if (code != null) {
        return AiFriendlyException('$prefix接口请求失败 [$code]，请稍后再试');
      }
    }
    return AiFriendlyException('$prefix请求失败，请检查配置或稍后再试');
  }

  static String _stripCodeFences(String raw) {
    var text = raw.trim();
    final fenceMatch = RegExp(
      r'```(?:json)?\s*([\s\S]*?)\s*```',
      caseSensitive: false,
    ).firstMatch(text);
    if (fenceMatch != null) {
      text = fenceMatch.group(1)?.trim() ?? text;
    }
    final firstBrace = text.indexOf('{');
    final lastBrace = text.lastIndexOf('}');
    if (firstBrace >= 0 && lastBrace > firstBrace) {
      text = text.substring(firstBrace, lastBrace + 1);
    }
    return text.trim();
  }

  static AiStructuredReply parseStructuredReply(
    String rawText, {
    bool usedFallback = false,
  }) {
    final cleaned = _stripCodeFences(rawText);
    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map) {
        final reply = (decoded['reply'] ?? '').toString().trim();
        final rawAction = (decoded['action'] ?? 'none').toString().trim();
        const moodSet = {'idle', 'laugh', 'shock', 'smug'};
        String mood = (decoded['mood'] ?? decoded['pet_action'] ?? 'idle')
            .toString()
            .trim()
            .toLowerCase();
        String navAction = rawAction.isEmpty ? 'none' : rawAction;
        if (moodSet.contains(rawAction.toLowerCase())) {
          mood = rawAction.toLowerCase();
          navAction = 'none';
        }
        if (!moodSet.contains(mood)) mood = 'idle';
        final params = <String, String>{};
        final rawParams = decoded['params'];
        if (rawParams is Map) {
          for (final entry in rawParams.entries) {
            final v = entry.value?.toString().trim() ?? '';
            if (v.isNotEmpty) {
              params[entry.key.toString()] = v;
            }
          }
        }
        return AiStructuredReply(
          reply: reply.isEmpty ? rawText.trim() : reply,
          action: navAction, mood: mood,
          params: params,
          usedFallback: usedFallback,
        );
      }
    } catch (_) {}
    return AiStructuredReply(
      reply: rawText.trim(),
      action: 'none',
      usedFallback: usedFallback,
    );
  }

  static Future<String> _rawRequest({
    required Dio dio,
    required AiEndpointConfig endpoint,
    required List<Map<String, dynamic>> messages,
    bool jsonMode = false,
    bool recordStats = true,
    bool disableThinking = true,
    double temperature = 0.6,
    CancelToken? cancelToken,
  }) async {
    if (endpoint.baseUrl.trim().isEmpty ||
        endpoint.apiKey.trim().isEmpty ||
        endpoint.model.trim().isEmpty) {
      throw const AiFriendlyException('请先在「设置 - AI 助手与搭子」中填写 Base URL、API Key 与模型');
    }

    final body = <String, dynamic>{
      'model': endpoint.model.trim(),
      'messages': messages,
      'temperature': temperature,
      'max_tokens': jsonMode ? 384 : 512,
    };
    if (disableThinking && _isVolcengineArk(endpoint)) {
      body['thinking'] = const {'type': 'disabled'};
    }
    if (jsonMode) {
      body['response_format'] = {'type': 'json_object'};
    }

    Response<dynamic> resp;
    try {
      resp = await dio.post(
        _endpointUrl(endpoint.baseUrl),
        data: body,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Authorization': 'Bearer ${endpoint.apiKey.trim()}',
            'Content-Type': 'application/json',
          },
        ),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 400 &&
          (jsonMode || body.containsKey('thinking'))) {
        if (jsonMode) body.remove('response_format');
        if (body.containsKey('thinking')) {
          body.remove('thinking');
          body['reasoning_effort'] = 'none';
        }
        resp = await dio.post(
          _endpointUrl(endpoint.baseUrl),
          data: body,
          cancelToken: cancelToken,
          options: Options(
            headers: {
              'Authorization': 'Bearer ${endpoint.apiKey.trim()}',
              'Content-Type': 'application/json',
            },
          ),
        );
      } else {
        rethrow;
      }
    }

    final data = resp.data is String ? jsonDecode(resp.data as String) : resp.data;
    if (data is! Map) {
      throw const AiFriendlyException('模型返回格式异常，请稍后再试');
    }

    if (recordStats && data['usage'] is Map) {
      final usage = data['usage'] as Map;
      await AiCompanionStorage.recordUsage(
        promptTokens: (usage['prompt_tokens'] as num? ?? 0).toInt(),
        completionTokens: (usage['completion_tokens'] as num? ?? 0).toInt(),
      );
    }

    final choices = data['choices'];
    if (choices is List && choices.isNotEmpty) {
      final msg = choices.first['message'];
      if (msg is Map) {
        final content = msg['content'];
        if (content is String) return content;
        if (content is List) {
          return content
              .map((e) => e is Map ? (e['text'] ?? '').toString() : e.toString())
              .join();
        }
      }
    }
    throw const AiFriendlyException('模型未返回有效文本');
  }

  
static Future<String> transcribeAudio({
  required AiCompanionConfig config,
  required String filePath,
  String model = 'FunAudioLLM/SenseVoiceSmall',
}) async {
  final endpoint = config.resolveSummary();
  final apiKey = endpoint.apiKey.trim().isNotEmpty
      ? endpoint.apiKey.trim()
      : config.primary.apiKey.trim();
  if (apiKey.isEmpty) {
    throw const AiFriendlyException('请先在 AI 设置中填写硅基流动或主力 API Key');
  }
  final rawBase = endpoint.baseUrl.trim().isNotEmpty
      ? endpoint.baseUrl.trim()
      : 'https://api.siliconflow.cn/v1';
  final cleanBase = rawBase.replaceAll(RegExp(r'/+$'), '');
  final url = cleanBase.endsWith('/audio/transcriptions')
      ? cleanBase
      : '$cleanBase/audio/transcriptions';

  final form = FormData.fromMap({
    'file': await MultipartFile.fromFile(filePath, filename: 'voice.m4a'),
    'model': model,
  });

  try {
    final resp = await _dio.post(
      url,
      data: form,
      options: Options(
        headers: {'Authorization': 'Bearer $apiKey'},
      ),
    );
    final data = resp.data is String ? jsonDecode(resp.data as String) : resp.data;
    if (data is Map) {
      return (data['text'] ?? '').toString().trim();
    }
    return '';
  } catch (e) {
    throw _toFriendlyError(e);
  }
}

static Future<String> testConnection(AiCompanionConfig config) async {
    try {
      final sw = Stopwatch()..start();
      final res = await _rawRequest(
        dio: _dio,
        endpoint: config.primary,
        messages: const [
          {'role': 'user', 'content': '请仅回复 OK'},
        ],
        jsonMode: false,
        recordStats: false,
        disableThinking: config.disableThinking,
        temperature: 0.1,
      );
      sw.stop();
      return '主力模型连接成功（${sw.elapsedMilliseconds}ms）：${res.trim()}';
    } catch (e) {
      throw _toFriendlyError(e);
    }
  }

  static Future<AiStructuredReply> chatCompletion({
    required AiCompanionConfig config,
    required String systemPrompt,
    required List<AiTurn> history,
    required String userPrompt,
    bool forceJson = true,
    bool cancelPrevious = true,
  }) async {
    CancelToken? cancelToken;
    if (cancelPrevious) {
      if (_activeChatCancelToken != null && !_activeChatCancelToken!.isCancelled) {
        _activeChatCancelToken!.cancel('superseded');
      }
      cancelToken = CancelToken();
      _activeChatCancelToken = cancelToken;
    }

    final trimmed = history.length > config.maxHistoryTurns * 2
        ? history.sublist(history.length - config.maxHistoryTurns * 2)
        : history;

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      for (final h in trimmed) {'role': h.role, 'content': h.content},
      {'role': 'user', 'content': userPrompt},
    ];

    try {
      final raw = await _rawRequest(
        dio: _dio,
        endpoint: config.primary,
        messages: messages,
        jsonMode: forceJson,
        disableThinking: config.disableThinking,
        cancelToken: cancelToken,
      );
      return parseStructuredReply(raw);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) {
        throw _toFriendlyError(e);
      }
      final fb = config.resolveFallback();
      final isDifferentFallback = fb.apiKey.isNotEmpty &&
          (fb.baseUrl != config.primary.baseUrl ||
              fb.model != config.primary.model ||
              fb.apiKey != config.primary.apiKey);

      if (_shouldFallback(e) && isDifferentFallback) {
        try {
          final raw = await _rawRequest(
            dio: _dio,
            endpoint: fb,
            messages: messages,
            jsonMode: forceJson,
            disableThinking: config.disableThinking,
            cancelToken: cancelToken,
          );
          return parseStructuredReply(raw, usedFallback: true);
        } catch (fbErr) {
          throw _toFriendlyError(fbErr, triedFallback: true);
        }
      }
      throw _toFriendlyError(e);
    } catch (e) {
      throw _toFriendlyError(e);
    } finally {
      if (identical(_activeChatCancelToken, cancelToken)) {
        _activeChatCancelToken = null;
      }
    }
  }

  
static Future<AiStructuredReply> videoCompletion({
  required AiCompanionConfig config,
  required Uint8List videoBytes,
  required String prompt,
  required String systemPrompt,
}) async {
  if (_activeVisionCancelToken != null && !_activeVisionCancelToken!.isCancelled) {
    _activeVisionCancelToken!.cancel('superseded');
  }
  final cancelToken = CancelToken();
  _activeVisionCancelToken = cancelToken;
  final endpoint = config.resolveVision();
  final b64 = await compute(_encodeBase64Isolate, videoBytes);
  final messages = <Map<String, dynamic>>[
    {'role': 'system', 'content': systemPrompt},
    {
      'role': 'user',
      'content': [
        {'type': 'text', 'text': prompt},
        {'type': 'video_url', 'video_url': {'url': 'data:video/mp4;base64,$b64'}},
      ],
    },
  ];
  try {
    final raw = await _rawRequest(dio: _videoDio, endpoint: endpoint, messages: messages, jsonMode: false, disableThinking: config.disableThinking, cancelToken: cancelToken);
    return parseStructuredReply(raw);
  } catch (e) {
    throw _toFriendlyError(e);
  } finally {
    if (identical(_activeVisionCancelToken, cancelToken)) _activeVisionCancelToken = null;
  }
}

static Future<AiStructuredReply> visionCompletion({
    required AiCompanionConfig config,
    required Uint8List imageBytes,
    required String prompt,
    required String systemPrompt,
  }) async {
    if (_activeVisionCancelToken != null &&
        !_activeVisionCancelToken!.isCancelled) {
      _activeVisionCancelToken!.cancel('superseded');
    }
    final cancelToken = CancelToken();
    _activeVisionCancelToken = cancelToken;

    final endpoint = config.resolveVision();
    final mime = imageBytes.length >= 2 && imageBytes[0] == 0xFF && imageBytes[1] == 0xD8
        ? 'image/jpeg'
        : 'image/png';
    final b64 = await compute(_encodeBase64Isolate, imageBytes);
    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': prompt},
          {
            'type': 'image_url',
            'image_url': {'url': 'data:$mime;base64,$b64'},
          },
        ],
      },
    ];

    try {
      final raw = await _rawRequest(
        dio: _visionDio,
        endpoint: endpoint,
        messages: messages,
        jsonMode: false,
        disableThinking: config.disableThinking,
        cancelToken: cancelToken,
      );
      return parseStructuredReply(raw);
    } catch (e) {
      throw _toFriendlyError(e);
    } finally {
      if (identical(_activeVisionCancelToken, cancelToken)) {
        _activeVisionCancelToken = null;
      }
    }
  }

  static Future<AiDanmakuSummaryResult> summarizeDanmaku({
    required AiCompanionConfig config,
    required List<String> recentDanmaku,
  }) async {
    if (recentDanmaku.isEmpty) {
      return const AiDanmakuSummaryResult(isHighlight: false, summary: '');
    }
    final endpoint = config.resolveSummary();
    final joined = recentDanmaku.take(45).join('\n');
    try {
      final raw = await _rawRequest(
        dio: _dio,
        endpoint: endpoint,
        jsonMode: true,
        disableThinking: config.disableThinking,
        temperature: 0.2,
        messages: [
          {
            'role': 'system',
            'content':
                '你是直播弹幕高能检测与压缩器。仅输出 JSON：{"is_highlight": true/false, "summary": "不超过50字的弹幕摘要"}。只有出现明显刷屏、爆笑、翻车、大额打赏或剧情高能时 is_highlight 才为 true。',
          },
          {
            'role': 'user',
            'content': '最近 15-20 秒弹幕：\n$joined',
          },
        ],
      );

      final cleaned = _stripCodeFences(raw);
      try {
        final decoded = jsonDecode(cleaned);
        if (decoded is Map) {
          return AiDanmakuSummaryResult(
            isHighlight: decoded['is_highlight'] == true,
            summary: (decoded['summary'] ?? '').toString().trim(),
          );
        }
      } catch (_) {}
      return AiDanmakuSummaryResult(
        isHighlight: false,
        summary: raw.trim(),
      );
    } catch (_) {
      return const AiDanmakuSummaryResult(isHighlight: false, summary: '');
    }
  }
}
