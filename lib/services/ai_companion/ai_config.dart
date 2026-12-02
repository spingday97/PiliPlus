import 'dart:convert';

import 'package:PiliPlus/utils/storage.dart';
import 'package:get/get.dart';

class AiEndpointConfig {
  final String baseUrl;
  final String apiKey;
  final String model;

  const AiEndpointConfig({
    required this.baseUrl,
    required this.apiKey,
    required this.model,
  });

  bool get isConfigured => baseUrl.trim().isNotEmpty && model.trim().isNotEmpty;

  AiEndpointConfig copyWith({
    String? baseUrl,
    String? apiKey,
    String? model,
  }) {
    return AiEndpointConfig(
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
    );
  }

  Map<String, dynamic> toJson() => {
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
      };

  factory AiEndpointConfig.fromJson(
    dynamic json, {
    required AiEndpointConfig fallback,
  }) {
    if (json is! Map) return fallback;
    return AiEndpointConfig(
      baseUrl: (json['baseUrl'] ?? fallback.baseUrl).toString(),
      apiKey: (json['apiKey'] ?? fallback.apiKey).toString(),
      model: (json['model'] ?? fallback.model).toString(),
    );
  }
}

class AiCompanionConfig {
  final bool enabled;
  final bool showFloatingBall;
  final bool autoDanmakuCompanion;
  final bool disableThinking;
  final bool deepWatchMode;
  final bool usePetAvatar;
  final String activeAvatarTheme;
  final String systemPrompt;
  final String glossary;
  final int maxHistoryTurns;
  final int dailyTokenLimit;
  final AiEndpointConfig primary;
  final AiEndpointConfig fallback;
  final AiEndpointConfig vision;
  final AiEndpointConfig summary;

  const AiCompanionConfig({
    this.enabled = true,
    this.showFloatingBall = true,
    this.autoDanmakuCompanion = false,
    this.disableThinking = true,
    this.deepWatchMode = false,
    this.usePetAvatar = true,
    this.activeAvatarTheme = '',
    this.systemPrompt =
        '你是用户的 B 站陪看搭子与语音/文字助手，语气自然口语化、有网感、懂二次元和直播梗。每次回复尽量简短（2-3 句），直接切中重点。',
    this.glossary = '',
    this.maxHistoryTurns = 6,
    this.dailyTokenLimit = 80000,
    this.primary = const AiEndpointConfig(
      baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
      apiKey: '',
      model: 'glm-4.7-flash',
    ),
    this.fallback = const AiEndpointConfig(
      baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
      apiKey: '',
      model: 'glm-4.7-flash',
    ),
    this.vision = const AiEndpointConfig(
      baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
      apiKey: '',
      model: 'glm-4.1v-thinking-flash',
    ),
    this.summary = const AiEndpointConfig(
      baseUrl: 'https://api.siliconflow.cn/v1',
      apiKey: '',
      model: 'Qwen/Qwen3-8B',
    ),
  });

  AiEndpointConfig resolveFallback() => AiEndpointConfig(
        baseUrl: fallback.baseUrl.trim().isEmpty
            ? primary.baseUrl.trim()
            : fallback.baseUrl.trim(),
        apiKey: fallback.apiKey.trim().isEmpty
            ? primary.apiKey.trim()
            : fallback.apiKey.trim(),
        model: fallback.model.trim().isEmpty
            ? primary.model.trim()
            : fallback.model.trim(),
      );

  AiEndpointConfig resolveVision() => AiEndpointConfig(
        baseUrl: vision.baseUrl.trim().isEmpty
            ? primary.baseUrl.trim()
            : vision.baseUrl.trim(),
        apiKey: vision.apiKey.trim().isEmpty
            ? primary.apiKey.trim()
            : vision.apiKey.trim(),
        model: vision.model.trim().isEmpty
            ? 'glm-4.1v-thinking-flash'
            : vision.model.trim(),
      );

  AiEndpointConfig resolveSummary() => AiEndpointConfig(
        baseUrl: summary.baseUrl.trim().isEmpty
            ? primary.baseUrl.trim()
            : summary.baseUrl.trim(),
        apiKey: summary.apiKey.trim().isEmpty
            ? primary.apiKey.trim()
            : summary.apiKey.trim(),
        model: summary.model.trim().isEmpty
            ? primary.model.trim()
            : summary.model.trim(),
      );

  bool get isReady =>
      primary.baseUrl.trim().isNotEmpty &&
      primary.apiKey.trim().isNotEmpty &&
      primary.model.trim().isNotEmpty;

  AiCompanionConfig copyWith({
    bool? enabled,
    bool? showFloatingBall,
    bool? autoDanmakuCompanion,
    bool? disableThinking,
    bool? deepWatchMode,
    bool? usePetAvatar,
    String? activeAvatarTheme,
    String? systemPrompt,
    String? glossary,
    int? maxHistoryTurns,
    int? dailyTokenLimit,
    AiEndpointConfig? primary,
    AiEndpointConfig? fallback,
    AiEndpointConfig? vision,
    AiEndpointConfig? summary,
  }) {
    return AiCompanionConfig(
      enabled: enabled ?? this.enabled,
      showFloatingBall: showFloatingBall ?? this.showFloatingBall,
      autoDanmakuCompanion: autoDanmakuCompanion ?? this.autoDanmakuCompanion,
      disableThinking: disableThinking ?? this.disableThinking,
      deepWatchMode: deepWatchMode ?? this.deepWatchMode,
      usePetAvatar: usePetAvatar ?? this.usePetAvatar,
      activeAvatarTheme: activeAvatarTheme ?? this.activeAvatarTheme,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      glossary: glossary ?? this.glossary,
      maxHistoryTurns: maxHistoryTurns ?? this.maxHistoryTurns,
      dailyTokenLimit: dailyTokenLimit ?? this.dailyTokenLimit,
      primary: primary ?? this.primary,
      fallback: fallback ?? this.fallback,
      vision: vision ?? this.vision,
      summary: summary ?? this.summary,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'showFloatingBall': showFloatingBall,
        'autoDanmakuCompanion': autoDanmakuCompanion,
    'disableThinking': disableThinking,
        'deepWatchMode': deepWatchMode,
        'usePetAvatar': usePetAvatar,
        'activeAvatarTheme': activeAvatarTheme,
        'systemPrompt': systemPrompt,
        'glossary': glossary,
        'maxHistoryTurns': maxHistoryTurns,
        'dailyTokenLimit': dailyTokenLimit,
        'primary': primary.toJson(),
        'fallback': fallback.toJson(),
        'vision': vision.toJson(),
        'summary': summary.toJson(),
      };

  factory AiCompanionConfig.fromJson(Map<String, dynamic> json) {
    const def = AiCompanionConfig();
    return AiCompanionConfig(
      enabled: json['enabled'] != false,
      showFloatingBall: json['showFloatingBall'] != false,
      autoDanmakuCompanion: json['autoDanmakuCompanion'] == true,
      disableThinking: json['disableThinking'] != false,
      deepWatchMode: json['deepWatchMode'] == true,
      usePetAvatar: json['usePetAvatar'] != false,
      activeAvatarTheme: (json['activeAvatarTheme'] ?? '').toString(),
      systemPrompt: (json['systemPrompt'] ?? def.systemPrompt).toString(),
      glossary: (json['glossary'] ?? '').toString(),
      maxHistoryTurns:
          (json['maxHistoryTurns'] as num? ?? def.maxHistoryTurns)
              .toInt()
              .clamp(2, 12),
      dailyTokenLimit:
          (json['dailyTokenLimit'] as num? ?? def.dailyTokenLimit)
              .toInt()
              .clamp(5000, 2000000),
      primary: AiEndpointConfig.fromJson(json['primary'], fallback: def.primary),
      fallback:
          AiEndpointConfig.fromJson(json['fallback'], fallback: def.fallback),
      vision: AiEndpointConfig.fromJson(json['vision'], fallback: def.vision),
      summary: AiEndpointConfig.fromJson(json['summary'], fallback: def.summary),
    );
  }
}

class AiStructuredReply {
  final String reply;
  final String action;
  final String mood;
  final Map<String, String> params;
  final bool usedFallback;

  const AiStructuredReply({
    required this.reply,
    this.action = 'none',
    this.mood = 'idle',
    this.params = const {},
    this.usedFallback = false,
  });

  String get keyword => (params['keyword'] ?? '').trim();
  String get roomId => (params['room_id'] ?? '').trim();
  String get bvid => (params['bvid'] ?? '').trim();
  String get mid => (params['mid'] ?? '').trim();
}

class AiCompanionTokenUsage {
  final String todayDate;
  final int todayPrompt;
  final int todayCompletion;
  final int todayRequests;
  final int totalPrompt;
  final int totalCompletion;
  final int totalRequests;

  const AiCompanionTokenUsage({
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

  AiCompanionTokenUsage add({required int prompt, required int completion}) {
    final today = currentDateStr();
    final sameDay = today == todayDate;
    return AiCompanionTokenUsage(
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

  factory AiCompanionTokenUsage.fromJson(Map<String, dynamic> json) {
    final today = currentDateStr();
    final sameDay = (json['todayDate'] ?? today).toString() == today;
    return AiCompanionTokenUsage(
      todayDate: today,
      todayPrompt: sameDay ? (json['todayPrompt'] as num? ?? 0).toInt() : 0,
      todayCompletion:
          sameDay ? (json['todayCompletion'] as num? ?? 0).toInt() : 0,
      todayRequests:
          sameDay ? (json['todayRequests'] as num? ?? 0).toInt() : 0,
      totalPrompt: (json['totalPrompt'] as num? ?? 0).toInt(),
      totalCompletion: (json['totalCompletion'] as num? ?? 0).toInt(),
      totalRequests: (json['totalRequests'] as num? ?? 0).toInt(),
    );
  }
}

abstract final class AiCompanionStorage {
  static const String _configKey = 'pili_ai_companion_config_v2';
  static const String _usageKey = 'pili_ai_companion_usage_v2';

  static final Rx<AiCompanionConfig> configNotifier =
      loadConfig().obs;

  static AiCompanionConfig loadConfig() {
    try {
      final raw = GStorage.setting.get(_configKey);
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return AiCompanionConfig.fromJson(Map<String, dynamic>.from(decoded));
        }
      }
    } catch (_) {}
    return const AiCompanionConfig();
  }

  static Future<void> saveConfig(AiCompanionConfig cfg) async {
    await GStorage.setting.put(_configKey, jsonEncode(cfg.toJson()));
    configNotifier.value = cfg;
  }

  static AiCompanionTokenUsage loadUsage() {
    try {
      final raw = GStorage.setting.get(_usageKey);
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return AiCompanionTokenUsage.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      }
    } catch (_) {}
    return AiCompanionTokenUsage(todayDate: AiCompanionTokenUsage.currentDateStr());
  }

  static Future<AiCompanionTokenUsage> recordUsage({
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
    final fresh = AiCompanionTokenUsage(
      todayDate: AiCompanionTokenUsage.currentDateStr(),
    );
    await GStorage.setting.put(_usageKey, jsonEncode(fresh.toJson()));
  }
}
