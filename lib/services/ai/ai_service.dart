import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:PiliPlus/utils/storage.dart';
import 'package:dio/dio.dart';

enum AiProviderType {
  openai('openai', 'OpenAI 兼容'),
  gemini('gemini', 'Gemini 原生');

  final String key;
  final String label;
  const AiProviderType(this.key, this.label);

  static AiProviderType fromKey(String? key) {
    return AiProviderType.values.firstWhere(
      (e) => e.key == key,
      orElse: () => AiProviderType.openai,
    );
  }
}

class AiPersona {
  final String id;
  final String name;
  final String systemPrompt;
  final String glossary;

  const AiPersona({
    required this.id,
    required this.name,
    required this.systemPrompt,
    this.glossary = '',
  });

  AiPersona copyWith({
    String? id,
    String? name,
    String? systemPrompt,
    String? glossary,
  }) {
    return AiPersona(
      id: id ?? this.id,
      name: name ?? this.name,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      glossary: glossary ?? this.glossary,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'systemPrompt': systemPrompt,
        'glossary': glossary,
      };

  factory AiPersona.fromJson(Map<String, dynamic> json) => AiPersona(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '未命名人设').toString(),
        systemPrompt: (json['systemPrompt'] ?? '').toString(),
        glossary: (json['glossary'] ?? '').toString(),
      );

  static List<AiPersona> defaults() => const [
        AiPersona(
          id: 'companion',
          name: '陪看吐槽搭子',
          systemPrompt:
              '你是用户的 B 站陪看搭子，语气自然口语化、有网感、懂二次元和直播梗。每次回复尽量简短（2-4 句），直接切中重点，不要写长篇大论或机器人套话。',
        ),
        AiPersona(
          id: 'assistant',
          name: '冷静总结助手',
          systemPrompt:
              '你是高效的 B 站内容助手，擅长快速提炼视频字幕、简介、评论和直播弹幕的核心信息。回答简洁清晰、分点直给，不废话。',
        ),
        AiPersona(
          id: 'vtuber_tl',
          name: '日V/外语翻译官',
          systemPrompt:
              '你熟悉日语 VTuber 直播文化与网络梗。请优先结合下方专有名词词表，将外语弹幕或台词翻译成自然地道的中文口语，必要时用一句话解释梗的出处。',
        ),
      ];
}

class AiChatMessage {
  final String role; // 'user' or 'assistant'
  final String content;
  final bool hasImage;
  final DateTime timestamp;

  AiChatMessage({
    required this.role,
    required this.content,
    this.hasImage = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  AiChatMessage copyWith({String? content}) => AiChatMessage(
        role: role,
        content: content ?? this.content,
        hasImage: hasImage,
        timestamp: timestamp,
      );
}

class AiTokenUsage {
  final String todayDate;
  final int todayPrompt;
  final int todayCompletion;
  final int todayRequests;
  final int totalPrompt;
  final int totalCompletion;
  final int totalRequests;

  const AiTokenUsage({
    required this.todayDate,
    this.todayPrompt = 0,
    this.todayCompletion = 0,
    this.todayRequests = 0,
    this.totalPrompt = 0,
    this.totalCompletion = 0,
    this.totalRequests = 0,
  });

  int get todayTotal => todayPrompt + todayCompletion;
  int get grandTotal => totalPrompt + totalCompletion;

  static String currentDateStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  AiTokenUsage add({required int prompt, required int completion}) {
    final today = currentDateStr();
    final sameDay = today == todayDate;
    return AiTokenUsage(
      todayDate: today,
      todayPrompt: (sameDay ? todayPrompt : 0) + prompt,
      todayCompletion: (sameDay ? todayCompletion : 0) + completion,
      todayRequests: (sameDay ? todayRequests : 0) + 1,
      totalPrompt: totalPrompt + prompt,
      totalCompletion: totalCompletion + completion,
      totalRequests: totalRequests + 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'todayDate': todayDate,
        'todayPrompt': todayPrompt,
        'todayCompletion': todayCompletion,
        'todayRequests': todayRequests,
        'totalPrompt': totalPrompt,
        'totalCompletion': totalCompletion,
        'totalRequests': totalRequests,
      };

  factory AiTokenUsage.fromJson(Map<String, dynamic> json) {
    final today = currentDateStr();
    final savedDate = (json['todayDate'] ?? today).toString();
    final sameDay = savedDate == today;
    return AiTokenUsage(
      todayDate: today,
      todayPrompt: sameDay ? (json['todayPrompt'] as num? ?? 0).toInt() : 0,
      todayCompletion:
          sameDay ? (json['todayCompletion'] as num? ?? 0).toInt() : 0,
      todayRequests: sameDay ? (json['todayRequests'] as num? ?? 0).toInt() : 0,
      totalPrompt: (json['totalPrompt'] as num? ?? 0).toInt(),
      totalCompletion: (json['totalCompletion'] as num? ?? 0).toInt(),
      totalRequests: (json['totalRequests'] as num? ?? 0).toInt(),
    );
  }
}

class AiConfig {
  final bool enabled;
  final AiProviderType provider;
  final String baseUrl;
  final String apiKey;
  final String textModel;
  final String visionModel;
  final String activePersonaId;
  final List<AiPersona> personas;
  final int maxHistoryTurns;
  final int dailyTokenLimit;

  const AiConfig({
    this.enabled = true,
    this.provider = AiProviderType.openai,
    this.baseUrl = 'https://api.deepseek.com/v1',
    this.apiKey = '',
    this.textModel = 'deepseek-chat',
    this.visionModel = '',
    this.activePersonaId = 'companion',
    required this.personas,
    this.maxHistoryTurns = 6,
    this.dailyTokenLimit = 50000,
  });

  factory AiConfig.initial() => AiConfig(personas: AiPersona.defaults());

  AiPersona get activePersona => personas.firstWhere(
        (e) => e.id == activePersonaId,
        orElse: () => personas.isNotEmpty
            ? personas.first
            : AiPersona.defaults().first,
      );

  bool get isConfigured => apiKey.trim().isNotEmpty && textModel.trim().isNotEmpty;

  AiConfig copyWith({
    bool? enabled,
    AiProviderType? provider,
    String? baseUrl,
    String? apiKey,
    String? textModel,
    String? visionModel,
    String? activePersonaId,
    List<AiPersona>? personas,
    int? maxHistoryTurns,
    int? dailyTokenLimit,
  }) {
    return AiConfig(
      enabled: enabled ?? this.enabled,
      provider: provider ?? this.provider,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      textModel: textModel ?? this.textModel,
      visionModel: visionModel ?? this.visionModel,
      activePersonaId: activePersonaId ?? this.activePersonaId,
      personas: personas ?? this.personas,
      maxHistoryTurns: maxHistoryTurns ?? this.maxHistoryTurns,
      dailyTokenLimit: dailyTokenLimit ?? this.dailyTokenLimit,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'provider': provider.key,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'textModel': textModel,
        'visionModel': visionModel,
        'activePersonaId': activePersonaId,
        'personas': personas.map((e) => e.toJson()).toList(),
        'maxHistoryTurns': maxHistoryTurns,
        'dailyTokenLimit': dailyTokenLimit,
      };

  factory AiConfig.fromJson(Map<String, dynamic> json) {
    final rawPersonas = json['personas'];
    final parsedPersonas = <AiPersona>[];
    if (rawPersonas is List) {
      for (final item in rawPersonas) {
        if (item is Map) {
          parsedPersonas.add(AiPersona.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return AiConfig(
      enabled: json['enabled'] != false,
      provider: AiProviderType.fromKey(json['provider']?.toString()),
      baseUrl: (json['baseUrl'] ?? 'https://api.deepseek.com/v1').toString(),
      apiKey: (json['apiKey'] ?? '').toString(),
      textModel: (json['textModel'] ?? 'deepseek-chat').toString(),
      visionModel: (json['visionModel'] ?? '').toString(),
      activePersonaId: (json['activePersonaId'] ?? 'companion').toString(),
      personas: parsedPersonas.isEmpty ? AiPersona.defaults() : parsedPersonas,
      maxHistoryTurns: (json['maxHistoryTurns'] as num? ?? 6).toInt().clamp(2, 12),
      dailyTokenLimit:
          (json['dailyTokenLimit'] as num? ?? 50000).toInt().clamp(5000, 2000000),
    );
  }
}

abstract final class AiStorage {
  static const String _configKey = 'pili_ai_config_v1';
  static const String _usageKey = 'pili_ai_usage_v1';

  static AiConfig loadConfig() {
    try {
      final raw = GStorage.setting.get(_configKey);
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return AiConfig.fromJson(Map<String, dynamic>.from(decoded));
        }
      }
    } catch (_) {}
    return AiConfig.initial();
  }

  static Future<void> saveConfig(AiConfig config) async {
    await GStorage.setting.put(_configKey, jsonEncode(config.toJson()));
  }

  static AiTokenUsage loadUsage() {
    try {
      final raw = GStorage.setting.get(_usageKey);
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return AiTokenUsage.fromJson(Map<String, dynamic>.from(decoded));
        }
      }
    } catch (_) {}
    return AiTokenUsage(todayDate: AiTokenUsage.currentDateStr());
  }

  static Future<AiTokenUsage> recordUsage({
    required int promptTokens,
    required int completionTokens,
  }) async {
    final next = loadUsage().add(
      prompt: promptTokens,
      completion: completionTokens,
    );
    await GStorage.setting.put(_usageKey, jsonEncode(next.toJson()));
    return next;
  }

  static Future<void> resetUsage() async {
    final fresh = AiTokenUsage(todayDate: AiTokenUsage.currentDateStr());
    await GStorage.setting.put(_usageKey, jsonEncode(fresh.toJson()));
  }
}

abstract final class AiDanmakuCompressor {
  static final RegExp _repeatHa = RegExp(r'[哈hH]{3,}');
  static final RegExp _repeat6 = RegExp(r'6{3,}');
  static final RegExp _repeatW = RegExp(r'[wWｗＷ]{3,}');
  static final RegExp _repeatQ = RegExp(r'[?？]{2,}');

  static String _normalize(String s) {
    var out = s.trim();
    if (out.isEmpty) return '';
    out = out.replaceAll(_repeatHa, '哈哈');
    out = out.replaceAll(_repeat6, '666');
    out = out.replaceAll(_repeatW, 'www');
    out = out.replaceAll(_repeatQ, '??');
    return out;
  }

  /// Compress raw danmaku strings locally before sending to LLM to save tokens.
  static String compress(List<String> rawMessages, {int maxDetailed = 22}) {
    if (rawMessages.isEmpty) return '（近期暂无弹幕）';

    final freq = <String, int>{};
    final informative = <String>[];
    final seenInformative = <String>{};

    for (final raw in rawMessages) {
      final norm = _normalize(raw);
      if (norm.isEmpty) continue;
      if (norm.length <= 4) {
        freq[norm] = (freq[norm] ?? 0) + 1;
      } else {
        if (seenInformative.add(norm)) {
          informative.add(norm);
        } else {
          freq[norm] = (freq[norm] ?? 1) + 1;
        }
      }
    }

    final sb = StringBuffer();
    final hotEntries = freq.entries.where((e) => e.value >= 2).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (hotEntries.isNotEmpty) {
      final topHot = hotEntries
          .take(8)
          .map((e) => '${e.key}×${e.value}')
          .join(', ');
      sb.writeln('【高频刷屏】$topHot');
    }

    final tail = informative.length > maxDetailed
        ? informative.sublist(informative.length - maxDetailed)
        : informative;
    if (tail.isNotEmpty) {
      sb.writeln('【近期弹幕】');
      for (final line in tail) {
        sb.writeln('- $line');
      }
    }
    final res = sb.toString().trim();
    return res.isEmpty ? '（近期暂无有效弹幕）' : res;
  }
}

class AiClient {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
    ),
  );

  static String _buildSystemPrompt(AiPersona persona) {
    final sb = StringBuffer(persona.systemPrompt.trim());
    if (persona.glossary.trim().isNotEmpty) {
      sb.writeln('\n\n【专有名词与词表参考】');
      sb.write(persona.glossary.trim());
    }
    return sb.toString();
  }

  static int _estimateTokens(String text) {
    if (text.isEmpty) return 0;
    return (text.length * 0.65).ceil();
  }

  static Future<String> testConnection(AiConfig config) async {
    if (!config.isConfigured) {
      throw Exception('请先填写 API Key 和模型名称');
    }
    final sw = Stopwatch()..start();
    final buf = StringBuffer();
    await for (final chunk in streamReply(
      config: config,
      history: const [],
      userPrompt: '请仅回复 OK',
      recordStats: false,
    )) {
      buf.write(chunk);
    }
    sw.stop();
    final reply = buf.toString().trim();
    return '连接成功（${sw.elapsedMilliseconds}ms）：${reply.isEmpty ? "OK" : reply}';
  }

  static Stream<String> streamReply({
    required AiConfig config,
    required List<AiChatMessage> history,
    required String userPrompt,
    String? ephemeralContext,
    Uint8List? imageBytes,
    AiPersona? personaOverride,
    bool recordStats = true,
  }) async* {
    if (!config.isConfigured) {
      throw Exception('请先在「设置 - AI 助手与搭子」中配置 API Key 与模型');
    }

    final persona = personaOverride ?? config.activePersona;
    final systemPrompt = _buildSystemPrompt(persona);
    final trimmedHistory = history.length > config.maxHistoryTurns * 2
        ? history.sublist(history.length - config.maxHistoryTurns * 2)
        : history;

    final currentUserText = (ephemeralContext != null && ephemeralContext.trim().isNotEmpty)
        ? '【当前瞬时上下文（仅用于本轮参考）】\n${ephemeralContext.trim()}\n\n【用户提问】\n$userPrompt'
        : userPrompt;

    final model = (imageBytes != null && config.visionModel.trim().isNotEmpty)
        ? config.visionModel.trim()
        : config.textModel.trim();

    if (config.provider == AiProviderType.gemini) {
      yield* _streamGemini(
        config: config,
        model: model,
        systemPrompt: systemPrompt,
        history: trimmedHistory,
        currentUserText: currentUserText,
        imageBytes: imageBytes,
        recordStats: recordStats,
      );
    } else {
      yield* _streamOpenAi(
        config: config,
        model: model,
        systemPrompt: systemPrompt,
        history: trimmedHistory,
        currentUserText: currentUserText,
        imageBytes: imageBytes,
        recordStats: recordStats,
      );
    }
  }

  static Stream<String> _streamOpenAi({
    required AiConfig config,
    required String model,
    required String systemPrompt,
    required List<AiChatMessage> history,
    required String currentUserText,
    Uint8List? imageBytes,
    required bool recordStats,
  }) async* {
    final base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final url = base.endsWith('/chat/completions')
        ? base
        : '$base/chat/completions';

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      for (final msg in history)
        {'role': msg.role, 'content': msg.content},
    ];

    if (imageBytes != null) {
      final mime = imageBytes.length >= 2 && imageBytes[0] == 0xFF && imageBytes[1] == 0xD8
          ? 'image/jpeg'
          : 'image/png';
      final b64 = base64Encode(imageBytes);
      messages.add({
        'role': 'user',
        'content': [
          {'type': 'text', 'text': currentUserText},
          {
            'type': 'image_url',
            'image_url': {'url': 'data:$mime;base64,$b64'},
          },
        ],
      });
    } else {
      messages.add({'role': 'user', 'content': currentUserText});
    }

    final response = await _dio.post<ResponseBody>(
      url,
      data: {
        'model': model,
        'messages': messages,
        'stream': true,
        'stream_options': {'include_usage': true},
      },
      options: Options(
        responseType: ResponseType.stream,
        headers: {
          'Authorization': 'Bearer ${config.apiKey.trim()}',
          'Content-Type': 'application/json',
        },
      ),
    );

    final stream = response.data?.stream;
    if (stream == null) return;

    int promptTokens = 0;
    int completionTokens = 0;
    final outputBuf = StringBuffer();
    String leftover = '';

    await for (final chunk in stream.cast<List<int>>().transform(utf8.decoder)) {
      leftover += chunk;
      final lines = leftover.split('\n');
      leftover = lines.removeLast();

      for (final rawLine in lines) {
        final line = rawLine.trim();
        if (!line.startsWith('data:')) continue;
        final dataStr = line.substring(5).trim();
        if (dataStr.isEmpty || dataStr == '[DONE]') continue;
        try {
          final json = jsonDecode(dataStr) as Map<String, dynamic>;
          final usage = json['usage'];
          if (usage is Map) {
            promptTokens = (usage['prompt_tokens'] as num? ?? promptTokens).toInt();
            completionTokens =
                (usage['completion_tokens'] as num? ?? completionTokens).toInt();
          }
          final choices = json['choices'];
          if (choices is List && choices.isNotEmpty) {
            final delta = choices.first['delta'];
            if (delta is Map) {
              final text = delta['content']?.toString();
              if (text != null && text.isNotEmpty) {
                outputBuf.write(text);
                yield text;
              }
            }
          }
        } catch (_) {}
      }
    }

    if (recordStats) {
      if (promptTokens == 0 && completionTokens == 0) {
        promptTokens = _estimateTokens(systemPrompt) +
            _estimateTokens(currentUserText) +
            (imageBytes != null ? 260 : 0);
        completionTokens = _estimateTokens(outputBuf.toString());
      }
      await AiStorage.recordUsage(
        promptTokens: promptTokens,
        completionTokens: completionTokens,
      );
    }
  }

  static Stream<String> _streamGemini({
    required AiConfig config,
    required String model,
    required String systemPrompt,
    required List<AiChatMessage> history,
    required String currentUserText,
    Uint8List? imageBytes,
    required bool recordStats,
  }) async* {
    final base = (config.baseUrl.trim().isEmpty
            ? 'https://generativelanguage.googleapis.com'
            : config.baseUrl.trim())
        .replaceAll(RegExp(r'/+$'), '');
    final url =
        '$base/v1beta/models/$model:streamGenerateContent?alt=sse&key=${Uri.encodeQueryComponent(config.apiKey.trim())}';

    final contents = <Map<String, dynamic>>[
      for (final msg in history)
        {
          'role': msg.role == 'assistant' ? 'model' : 'user',
          'parts': [
            {'text': msg.content},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': currentUserText},
          if (imageBytes != null)
            {
              'inlineData': {
                'mimeType': 'image/png',
                'data': base64Encode(imageBytes),
              },
            },
        ],
      },
    ];

    final response = await _dio.post<ResponseBody>(
      url,
      data: {
        'systemInstruction': {
          'parts': [
            {'text': systemPrompt},
          ],
        },
        'contents': contents,
      },
      options: Options(
        responseType: ResponseType.stream,
        headers: {'Content-Type': 'application/json'},
      ),
    );

    final stream = response.data?.stream;
    if (stream == null) return;

    int promptTokens = 0;
    int completionTokens = 0;
    final outputBuf = StringBuffer();
    String leftover = '';

    await for (final chunk in stream.cast<List<int>>().transform(utf8.decoder)) {
      leftover += chunk;
      final lines = leftover.split('\n');
      leftover = lines.removeLast();

      for (final rawLine in lines) {
        final line = rawLine.trim();
        if (!line.startsWith('data:')) continue;
        final dataStr = line.substring(5).trim();
        if (dataStr.isEmpty) continue;
        try {
          final json = jsonDecode(dataStr) as Map<String, dynamic>;
          final usage = json['usageMetadata'];
          if (usage is Map) {
            promptTokens =
                (usage['promptTokenCount'] as num? ?? promptTokens).toInt();
            completionTokens =
                (usage['candidatesTokenCount'] as num? ?? completionTokens)
                    .toInt();
          }
          final candidates = json['candidates'];
          if (candidates is List && candidates.isNotEmpty) {
            final parts = candidates.first['content']?['parts'];
            if (parts is List) {
              for (final p in parts) {
                final text = p['text']?.toString();
                if (text != null && text.isNotEmpty) {
                  outputBuf.write(text);
                  yield text;
                }
              }
            }
          }
        } catch (_) {}
      }
    }

    if (recordStats) {
      if (promptTokens == 0 && completionTokens == 0) {
        promptTokens = _estimateTokens(systemPrompt) +
            _estimateTokens(currentUserText) +
            (imageBytes != null ? 260 : 0);
        completionTokens = _estimateTokens(outputBuf.toString());
      }
      await AiStorage.recordUsage(
        promptTokens: promptTokens,
        completionTokens: completionTokens,
      );
    }
  }
}
