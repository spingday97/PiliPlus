import 'dart:convert';
import 'dart:typed_data';

import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:dio/dio.dart';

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

class AiCompanionClient {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
      sendTimeout: const Duration(seconds: 8),
    ),
  );

  static final Dio _visionDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 25),
      sendTimeout: const Duration(seconds: 15),
    ),
  );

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
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.connectionError) {
        return true;
      }
      final code = error.response?.statusCode ?? 0;
      if (code == 429 || (code >= 500 && code < 600)) {
        return true;
      }
    }
    return false;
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
        final action = (decoded['action'] ?? 'none').toString().trim();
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
          action: action.isEmpty ? 'none' : action,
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
    double temperature = 0.6,
  bool disableThinking = true,
  }) async {
    if (endpoint.baseUrl.trim().isEmpty ||
        endpoint.apiKey.trim().isEmpty ||
        endpoint.model.trim().isEmpty) {
      throw Exception('请先在「设置 - AI 助手与搭子」中填写 Base URL、API Key 与模型');
    }

    final body = <String, dynamic>{
      'model': endpoint.model.trim(),
      'messages': messages,
      'temperature': temperature,
    };
    if (jsonMode) {
      body['response_format'] = {'type': 'json_object'};
    }
if (disableThinking && _isVolcengineArk(endpoint)) {
  body['thinking'] = const {'type': 'disabled'};
}

    Response<dynamic> resp;
    try {
      resp = await dio.post(
        _endpointUrl(endpoint.baseUrl),
        data: body,
        options: Options(
          headers: {
            'Authorization': 'Bearer ${endpoint.apiKey.trim()}',
            'Content-Type': 'application/json',
          },
        ),
      );
    } on DioException catch (e) {
      // Some OpenAI-compatible endpoints reject response_format: json_object
      if (jsonMode && e.response?.statusCode == 400) {
        body.remove('response_format');
        resp = await dio.post(
          _endpointUrl(endpoint.baseUrl),
          data: body,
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
      throw Exception('模型返回格式异常');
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
    throw Exception('模型未返回有效文本');
  }

  static Future<String> testConnection(AiCompanionConfig config) async {
    final sw = Stopwatch()..start();
    final res = await _rawRequest(
      dio: _dio,
      endpoint: config.primary,
      messages: const [
        {'role': 'user', 'content': '请仅回复 OK'},
      ],
      jsonMode: false,
      recordStats: false,
      temperature: 0.1,
disableThinking: config.disableThinking,
    );
    sw.stop();
    return '主力模型连接成功（${sw.elapsedMilliseconds}ms）：${res.trim()}';
  }

  static Future<AiStructuredReply> chatCompletion({
    required AiCompanionConfig config,
    required String systemPrompt,
    required List<AiTurn> history,
    required String userPrompt,
    bool forceJson = true,
  }) async {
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
      );
      return parseStructuredReply(raw);
    } catch (e) {
      final fb = config.resolveFallback();
      final canFallback = _shouldFallback(e) &&
          fb.apiKey.isNotEmpty &&
          (fb.baseUrl != config.primary.baseUrl ||
              fb.model != config.primary.model ||
              fb.apiKey != config.primary.apiKey);
      if (canFallback) {
        final raw = await _rawRequest(
          dio: _dio,
          endpoint: fb,
          messages: messages,
          jsonMode: forceJson,
disableThinking: config.disableThinking,
        );
        return parseStructuredReply(raw, usedFallback: true);
      }
      rethrow;
    }
  }

  static Future<AiStructuredReply> visionCompletion({
    required AiCompanionConfig config,
    required Uint8List imageBytes,
    required String prompt,
    required String systemPrompt,
  }) async {
    final endpoint = config.resolveVision();
    final b64 = base64Encode(imageBytes);
    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': prompt},
          {
            'type': 'image_url',
            'image_url': {'url': 'data:image/png;base64,$b64'},
          },
        ],
      },
    ];

    final raw = await _rawRequest(
      dio: _visionDio,
      endpoint: endpoint,
      messages: messages,
      jsonMode: false,
disableThinking: config.disableThinking,
    );
    return parseStructuredReply(raw);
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
    final raw = await _rawRequest(
      dio: _dio,
      endpoint: endpoint,
      jsonMode: true,
      temperature: 0.2,
disableThinking: config.disableThinking,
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
  }
}
