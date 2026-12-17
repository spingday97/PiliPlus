import 'package:PiliPlus/services/ai_companion/ai_client.dart';
import 'dart:io';
import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:PiliPlus/services/ai_companion/avatar_theme_manager.dart';
import 'package:PiliPlus/services/ai_companion/ai_floating_overlay.dart';
import 'package:PiliPlus/services/ai_companion/pet_memory_store.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class AiSettingPage extends StatefulWidget {
  const AiSettingPage({super.key});

  @override
  State<AiSettingPage> createState() => _AiSettingPageState();
}

class _AiSettingPageState extends State<AiSettingPage> {
  late AiCompanionConfig _config;
  late AiCompanionTokenUsage _usage;

  late final TextEditingController _primaryUrl;
  late final TextEditingController _primaryKey;
  late final TextEditingController _primaryModel;

  late final TextEditingController _fallbackUrl;
  late final TextEditingController _fallbackKey;
  late final TextEditingController _fallbackModel;

  late final TextEditingController _visionUrl;
  late final TextEditingController _visionKey;
  late final TextEditingController _visionModel;

  late final TextEditingController _summaryUrl;
  late final TextEditingController _summaryKey;
  late final TextEditingController _summaryModel;

  late final TextEditingController _systemPrompt;
  late final TextEditingController _glossary;

  bool _obscureKeys = true;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _config = AiCompanionStorage.loadConfig();
    _usage = AiCompanionStorage.loadUsage();

    _primaryUrl = TextEditingController(text: _config.primary.baseUrl);
    _primaryKey = TextEditingController(text: _config.primary.apiKey);
    _primaryModel = TextEditingController(text: _config.primary.model);

    _fallbackUrl = TextEditingController(text: _config.fallback.baseUrl);
    _fallbackKey = TextEditingController(text: _config.fallback.apiKey);
    _fallbackModel = TextEditingController(text: _config.fallback.model);

    _visionUrl = TextEditingController(text: _config.vision.baseUrl);
    _visionKey = TextEditingController(text: _config.vision.apiKey);
    _visionModel = TextEditingController(text: _config.vision.model);

    _summaryUrl = TextEditingController(text: _config.summary.baseUrl);
    _summaryKey = TextEditingController(text: _config.summary.apiKey);
    _summaryModel = TextEditingController(text: _config.summary.model);

    _systemPrompt = TextEditingController(text: _config.systemPrompt);
    _glossary = TextEditingController(text: _config.glossary);
  }

  @override
  void dispose() {
    _primaryUrl.dispose();
    _primaryKey.dispose();
    _primaryModel.dispose();
    _fallbackUrl.dispose();
    _fallbackKey.dispose();
    _fallbackModel.dispose();
    _visionUrl.dispose();
    _visionKey.dispose();
    _visionModel.dispose();
    _summaryUrl.dispose();
    _summaryKey.dispose();
    _summaryModel.dispose();
    _systemPrompt.dispose();
    _glossary.dispose();
    super.dispose();
  }

  Future<void> _save({bool toast = false}) async {
    _config = _config.copyWith(
      systemPrompt: _systemPrompt.text.trim(),
      glossary: _glossary.text.trim(),
      primary: AiEndpointConfig(
        baseUrl: _primaryUrl.text.trim(),
        apiKey: _primaryKey.text.trim(),
        model: _primaryModel.text.trim(),
      ),
      fallback: AiEndpointConfig(
        baseUrl: _fallbackUrl.text.trim(),
        apiKey: _fallbackKey.text.trim(),
        model: _fallbackModel.text.trim(),
      ),
      vision: AiEndpointConfig(
        baseUrl: _visionUrl.text.trim(),
        apiKey: _visionKey.text.trim(),
        model: _visionModel.text.trim(),
      ),
      summary: AiEndpointConfig(
        baseUrl: _summaryUrl.text.trim(),
        apiKey: _summaryKey.text.trim(),
        model: _summaryModel.text.trim(),
      ),
    );
    await AiCompanionStorage.saveConfig(_config);
    AiFloatingController.instance.autoCompanion.value =
        _config.autoDanmakuCompanion;
    AiFloatingController.instance.syncAutoTimer();
    if (toast) {
      SmartDialog.showToast('AI 搭子配置已保存');
    }
  }

  void _applyZhipuPreset() {
    setState(() {
      _primaryUrl.text = 'https://open.bigmodel.cn/api/paas/v4';
      _primaryModel.text = 'glm-4.7-flash';
      _fallbackUrl.text = 'https://open.bigmodel.cn/api/paas/v4';
      _fallbackModel.text = 'glm-4.7-flash';
      _visionUrl.text = 'https://open.bigmodel.cn/api/paas/v4';
      _visionModel.text = 'glm-4.1v-thinking-flash';
    });
    _save(toast: true);
  }

  void _applyArkPreset() {
    setState(() {
      _primaryUrl.text = 'https://ark.cn-beijing.volces.com/api/v3';
      _primaryModel.text = 'doubao-seed-evolving';
      _fallbackUrl.text = 'https://ark.cn-beijing.volces.com/api/v3';
      _fallbackModel.text = 'doubao-seed-evolving';
      _visionUrl.text = 'https://ark.cn-beijing.volces.com/api/v3';
      _visionModel.text = 'doubao-seed-evolving';
      _summaryUrl.text = 'https://ark.cn-beijing.volces.com/api/v3';
      _summaryModel.text = 'doubao-seed-evolving';
    });
    _save(toast: true);
  }

  Future<void> _testPrimary() async {
    if (_testing) return;
    await _save();
    setState(() => _testing = true);
    try {
      final msg = await AiCompanionClient.testConnection(_config);
      SmartDialog.showToast(msg);
    } catch (e) {
      SmartDialog.showToast('连接失败：$e');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    String? hint,
    bool isSecret = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        obscureText: isSecret && _obscureKeys,
        maxLines: isSecret ? 1 : maxLines,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
          suffixIcon: isSecret
              ? IconButton(
                  icon: Icon(
                    _obscureKeys ? Icons.visibility_off : Icons.visibility,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _obscureKeys = !_obscureKeys),
                )
              : null,
        ),
        onChanged: (_) => _save(),
      ),
    );
  }

  Widget _buildSectionCard({
    required ThemeData theme,
    required String title,
    String? subtitle,
    required List<Widget> children,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: Get.back,
        ),
        title: const Text('AI 陪看与语音/文字搭子'),
        actions: [
          TextButton.icon(
            onPressed: () => _save(toast: true),
            icon: const Icon(Icons.save_outlined, size: 18),
            label: const Text('保存'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 48),
        children: [
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('启用 AI 搭子模块'),
                  subtitle: const Text('统一使用 OpenAI 兼容接口（/v1/chat/completions）'),
                  value: _config.enabled,
                  onChanged: (v) {
                    setState(() => _config = _config.copyWith(enabled: v));
                    _save();
                  },
                ),
                SwitchListTile(
                  title: const Text('显示全局可拖动悬浮球'),
                  subtitle: const Text('点击展开半透明聊天气泡面板，不遮挡主画面'),
                  value: _config.showFloatingBall,
                  onChanged: (v) {
                    setState(
                      () => _config = _config.copyWith(showFloatingBall: v),
                    );
                    _save();
                  },
                ),
                SwitchListTile(
                  title: const Text('使用虚拟宠物形象'),
                  subtitle: const Text('开启显示动态Q版角色，关闭则切换为44dp极简悬浮球'),
                  value: _config.usePetAvatar,
                  onChanged: (v) { setState(() => _config = _config.copyWith(usePetAvatar: v)); _save(); AiFloatingController.instance.usePetAvatar.value = v; },
                ),
                SwitchListTile(
                  title: const Text('自动弹幕陪看（默认关闭）'),
                  subtitle: const Text('每 30 秒用轻量模型检测高能弹幕，有高能才主动搭话'),
                  value: _config.autoDanmakuCompanion,
                  onChanged: (v) {
                    setState(
                      () => _config = _config.copyWith(autoDanmakuCompanion: v),
                    );
                    _save();
                  },
                ),
SwitchListTile(
  title: const Text('关闭深度思考（推荐，加速响应）'),
  subtitle: const Text('命中火山方舟节点时自动注入 thinking: disabled，降低首字延迟'),
  value: _config.disableThinking,
  onChanged: (v) {
    setState(
      () => _config = _config.copyWith(disableThinking: v),
    );
    _save();
  },
),
              ],
            ),
          ),
          _buildSectionCard(
            theme: theme,
            title: '1. 主力模型（陪看 + 指令控制）',
            subtitle: '超时（>8s）或 429/5xx 时自动切到下方兜底模型',
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    label: const Text('智谱默认预设'),
                    onPressed: _applyZhipuPreset,
                  ),
                  ActionChip(
                    label: const Text('火山方舟 + 硅基流动预设'),
                    onPressed: _applyArkPreset,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildField(
                controller: _primaryUrl,
                label: 'Base URL',
                hint: 'https://open.bigmodel.cn/api/paas/v4',
              ),
              _buildField(
                controller: _primaryKey,
                label: 'API Key',
                isSecret: true,
              ),
              _buildField(
                controller: _primaryModel,
                label: '模型名',
                hint: 'glm-4.7-flash',
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: _testing ? null : _testPrimary,
                  icon: _testing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check_outlined, size: 18),
                  label: Text(_testing ? '测试中...' : '测试主力模型'),
                ),
              ),
            ],
          ),
          _buildSectionCard(
            theme: theme,
            title: '2. 兜底模型（Fallback）',
            subtitle: 'API Key 留空则复用主力模型 Key',
            children: [
              _buildField(
                controller: _fallbackUrl,
                label: 'Base URL',
                hint: 'https://open.bigmodel.cn/api/paas/v4',
              ),
              _buildField(
                controller: _fallbackKey,
                label: 'API Key（可选）',
                isSecret: true,
              ),
              _buildField(
                controller: _fallbackModel,
                label: '模型名',
                hint: 'glm-4.7-flash',
              ),
            ],
          ),
          _buildSectionCard(
            theme: theme,
            title: '3. 视觉模型（截帧识图）',
            subtitle: '用于「看一眼画面」，API Key 留空则复用主力 Key',
            children: [
              _buildField(
                controller: _visionUrl,
                label: 'Base URL',
                hint: 'https://open.bigmodel.cn/api/paas/v4',
              ),
              _buildField(
                controller: _visionKey,
                label: 'API Key（可选）',
                isSecret: true,
              ),
              _buildField(
                controller: _visionModel,
                label: '模型名',
                hint: 'glm-4.1v-thinking-flash',
              ),
            ],
          ),
          _buildSectionCard(
            theme: theme,
            title: '4. 弹幕摘要模型（高频轻量）',
            subtitle: '用于定时压缩直播间弹幕与高能检测，Key 留空则复用主力 Key',
            children: [
              _buildField(
                controller: _summaryUrl,
                label: 'Base URL',
                hint: 'https://api.siliconflow.cn/v1',
              ),
              _buildField(
                controller: _summaryKey,
                label: 'API Key（可选）',
                isSecret: true,
              ),
              _buildField(
                controller: _summaryModel,
                label: '模型名',
                hint: 'Qwen/Qwen3-8B',
              ),
            ],
          ),
          _buildSectionCard(
            theme: theme,
            title: '人设与专属词表',
            children: [
              _buildField(
                controller: _systemPrompt,
                label: 'System Prompt（搭子性格）',
                maxLines: 4,
              ),
              _buildField(
                controller: _glossary,
                label: '专属词表 / 主播备注（可选）',
                hint: '每行一条，例如：火羽 = 火羽ひのめ',
                maxLines: 3,
              ),
            ],
          ),
          _buildSectionCard(
            theme: theme,
            title: '形象主题管理',
            subtitle: '支持导入多套 .zip 动作主题包（含 idle/laugh/shock/smug/drag/peek/peek_bottom），点击即切',
            children: [
              Obx(() {
                final _ = AiAvatarThemeManager.themeVersion.value;
                final active = AiCompanionStorage.configNotifier.value.activeAvatarTheme;
                return FutureBuilder<List<AiAvatarThemeInfo>>(
                  future: AiAvatarThemeManager.listThemes(),
                  builder: (context, snap) {
                    final themes = snap.data ?? const <AiAvatarThemeInfo>[];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            try {
                              final name = await AiAvatarThemeManager.importZipTheme();
                              if (name != null) {
                                SmartDialog.showToast('已导入并切换主题：$name');
                              }
                            } catch (e) {
                              SmartDialog.showToast('导入失败：$e');
                            }
                          },
                          icon: const Icon(Icons.folder_zip_outlined, size: 18),
                          label: const Text('导入形象主题 (.zip)'),
                        ),
                        const SizedBox(height: 8),
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset(
                              'assets/images/ai_avatar/idle.webp',
                              width: 40,
                              height: 40,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(Icons.pets_outlined),
                            ),
                          ),
                          title: const Text('默认内置主题'),
                          subtitle: const Text('App 内置动作资源'),
                          trailing: active.isEmpty
                              ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                              : const Text('点击切换'),
                          onTap: () async {
                            await AiAvatarThemeManager.selectTheme('');
                            SmartDialog.showToast('已切换为默认内置主题');
                          },
                        ),
                        for (final t in themes)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: t.previewPath != null
                                  ? Image.file(
                                      File(t.previewPath!),
                                      width: 40,
                                      height: 40,
                                      fit: BoxFit.contain,
                                    )
                                  : const Icon(Icons.pets_outlined),
                            ),
                            title: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text('${t.moodCount}/7 动作'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (active == t.name)
                                  Icon(Icons.check_circle, color: theme.colorScheme.primary),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  onPressed: () async {
                                    await AiAvatarThemeManager.deleteTheme(t.name);
                                    SmartDialog.showToast('已删除主题：${t.name}');
                                  },
                                ),
                              ],
                            ),
                            onTap: () async {
                              await AiAvatarThemeManager.selectTheme(t.name);
                              SmartDialog.showToast('已切换主题：${t.name}');
                            },
                          ),
                      ],
                    );
                  },
                );
              }),
            ],
          ),
          _buildSectionCard(theme: theme, title: '搭子的长期记忆', subtitle: '自动记住常看 UP 主与分区，支持随时查看或清空', children: [Obx(() { PetMemoryStore.ensureLoaded(); final mems = PetMemoryStore.items; if (mems.isEmpty) { return Text('暂无记忆记录，看几个视频就会自动记住你的偏好。', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)); } return Column(children: [for (int i = 0; i < mems.length; i++) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(mems[i].text, style: theme.textTheme.bodySmall), trailing: IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () => PetMemoryStore.removeAt(i))), Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () async { await PetMemoryStore.clear(); SmartDialog.showToast('已清空搭子记忆'); }, child: const Text('清空全部记忆')))]); })]),
          _buildSectionCard(
            theme: theme,
            title: 'Token 消耗统计',
            children: [
              Text(
                '今日已用：${_usage.todayTotal} tokens（请求 ${_usage.todayRequests} 次）',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                '累计已用：${_usage.grandTotal} tokens（输入 ${_usage.totalPrompt} · 输出 ${_usage.totalCompletion} · 共 ${_usage.totalRequests} 次）',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    await AiCompanionStorage.resetUsage();
                    setState(() => _usage = AiCompanionStorage.loadUsage());
                    SmartDialog.showToast('已清零 Token 统计');
                  },
                  child: const Text('清零统计'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
