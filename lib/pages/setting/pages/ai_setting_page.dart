import 'package:PiliPlus/services/ai/ai_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

class AiSettingPage extends StatefulWidget {
  const AiSettingPage({super.key});

  @override
  State<AiSettingPage> createState() => _AiSettingPageState();
}

class _AiSettingPageState extends State<AiSettingPage> {
  late AiConfig _config;
  late AiTokenUsage _usage;

  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _textModelCtrl;
  late final TextEditingController _visionModelCtrl;
  late final TextEditingController _limitCtrl;

  bool _obscureKey = true;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _config = AiStorage.loadConfig();
    _usage = AiStorage.loadUsage();
    _baseUrlCtrl = TextEditingController(text: _config.baseUrl);
    _apiKeyCtrl = TextEditingController(text: _config.apiKey);
    _textModelCtrl = TextEditingController(text: _config.textModel);
    _visionModelCtrl = TextEditingController(text: _config.visionModel);
    _limitCtrl = TextEditingController(text: _config.dailyTokenLimit.toString());
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _apiKeyCtrl.dispose();
    _textModelCtrl.dispose();
    _visionModelCtrl.dispose();
    _limitCtrl.dispose();
    super.dispose();
  }

  Future<void> _save({bool showToast = false}) async {
    final limit = int.tryParse(_limitCtrl.text.trim()) ?? _config.dailyTokenLimit;
    _config = _config.copyWith(
      baseUrl: _baseUrlCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      textModel: _textModelCtrl.text.trim(),
      visionModel: _visionModelCtrl.text.trim(),
      dailyTokenLimit: limit.clamp(5000, 2000000),
    );
    await AiStorage.saveConfig(_config);
    if (showToast) {
      SmartDialog.showToast('AI 配置已保存');
    }
  }

  void _applyQuickPreset(AiProviderType provider) {
    setState(() {
      if (provider == AiProviderType.openai) {
        _config = _config.copyWith(
          provider: AiProviderType.openai,
          baseUrl: 'https://api.deepseek.com/v1',
          textModel: 'deepseek-chat',
          visionModel: '',
        );
      } else {
        _config = _config.copyWith(
          provider: AiProviderType.gemini,
          baseUrl: 'https://generativelanguage.googleapis.com',
          textModel: 'gemini-2.5-flash',
          visionModel: 'gemini-2.5-flash',
        );
      }
      _baseUrlCtrl.text = _config.baseUrl;
      _textModelCtrl.text = _config.textModel;
      _visionModelCtrl.text = _config.visionModel;
    });
    _save();
  }

  Future<void> _testConnection() async {
    if (_testing) return;
    await _save();
    setState(() => _testing = true);
    try {
      final msg = await AiClient.testConnection(_config);
      SmartDialog.showToast(msg);
    } catch (e) {
      SmartDialog.showToast('连接失败：$e');
    } finally {
      if (mounted) {
        setState(() => _testing = false);
      }
    }
  }

  Future<void> _editPersona([AiPersona? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final promptCtrl = TextEditingController(text: existing?.systemPrompt ?? '');
    final glossaryCtrl = TextEditingController(text: existing?.glossary ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? '新建人设' : '编辑人设'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: '人设名称',
                  hintText: '例如：日V 陪看搭子',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: promptCtrl,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'System Prompt（性格与回复要求）',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: glossaryCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: '专属词表 / 主播备注（可选）',
                  hintText: '每行一条，例如：火羽 = 火羽ひのめ',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('保存'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final name = nameCtrl.text.trim();
      final prompt = promptCtrl.text.trim();
      if (name.isEmpty || prompt.isEmpty) {
        SmartDialog.showToast('名称和 System Prompt 不能为空');
      } else {
        final list = List<AiPersona>.from(_config.personas);
        if (existing == null) {
          final id = 'custom_${DateTime.now().millisecondsSinceEpoch}';
          list.add(
            AiPersona(
              id: id,
              name: name,
              systemPrompt: prompt,
              glossary: glossaryCtrl.text.trim(),
            ),
          );
          _config = _config.copyWith(personas: list, activePersonaId: id);
        } else {
          final idx = list.indexWhere((e) => e.id == existing.id);
          if (idx >= 0) {
            list[idx] = existing.copyWith(
              name: name,
              systemPrompt: prompt,
              glossary: glossaryCtrl.text.trim(),
            );
            _config = _config.copyWith(personas: list);
          }
        }
        await _save(showToast: true);
        if (mounted) setState(() {});
      }
    }

    nameCtrl.dispose();
    promptCtrl.dispose();
    glossaryCtrl.dispose();
  }

  Future<void> _deletePersona(AiPersona persona) async {
    if (_config.personas.length <= 1) {
      SmartDialog.showToast('至少保留一个人设');
      return;
    }
    final list = _config.personas.where((e) => e.id != persona.id).toList();
    final nextActive = _config.activePersonaId == persona.id
        ? list.first.id
        : _config.activePersonaId;
    _config = _config.copyWith(personas: list, activePersonaId: nextActive);
    await _save(showToast: true);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = _config.dailyTokenLimit > 0
        ? (_usage.todayTotal / _config.dailyTokenLimit).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 助手与搭子'),
        actions: [
          TextButton.icon(
            onPressed: () => _save(showToast: true),
            icon: const Icon(Icons.save_outlined, size: 18),
            label: const Text('保存'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 48),
        children: [
          Card(
            child: SwitchListTile(
              title: const Text('启用 AI 助手与搭子'),
              subtitle: const Text('默认仅在手动触发时请求，不会后台偷跑 Token'),
              value: _config.enabled,
              onChanged: (v) {
                setState(() => _config = _config.copyWith(enabled: v));
                _save();
              },
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('模型与接口配置', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  SegmentedButton<AiProviderType>(
                    segments: AiProviderType.values
                        .map(
                          (e) => ButtonSegment<AiProviderType>(
                            value: e,
                            label: Text(e.label),
                          ),
                        )
                        .toList(),
                    selected: {_config.provider},
                    onSelectionChanged: (set) {
                      final p = set.first;
                      setState(() => _config = _config.copyWith(provider: p));
                      _save();
                    },
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('填入 DeepSeek 模板'),
                        onPressed: () => _applyQuickPreset(AiProviderType.openai),
                      ),
                      ActionChip(
                        label: const Text('填入 Gemini Flash 模板'),
                        onPressed: () => _applyQuickPreset(AiProviderType.gemini),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _baseUrlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Base URL',
                      hintText: 'https://api.deepseek.com/v1',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _save(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _apiKeyCtrl,
                    obscureText: _obscureKey,
                    decoration: InputDecoration(
                      labelText: 'API Key',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureKey ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () =>
                            setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                    onChanged: (_) => _save(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _textModelCtrl,
                    decoration: const InputDecoration(
                      labelText: '主力文本模型',
                      hintText: 'deepseek-chat / gemini-2.5-flash',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _save(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _visionModelCtrl,
                    decoration: const InputDecoration(
                      labelText: '视觉/看图模型（可选，留空复用主力模型）',
                      hintText: 'gemini-2.5-flash / gpt-4o-mini',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _save(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text('对话记忆轮数：${_config.maxHistoryTurns} 轮'),
                      ),
                      Slider(
                        value: _config.maxHistoryTurns.toDouble(),
                        min: 2,
                        max: 12,
                        divisions: 10,
                        label: '${_config.maxHistoryTurns}',
                        onChanged: (v) {
                          setState(() {
                            _config = _config.copyWith(maxHistoryTurns: v.round());
                          });
                          _save();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonalIcon(
                      onPressed: _testing ? null : _testConnection,
                      icon: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.network_check_outlined, size: 18),
                      label: Text(_testing ? '测试中...' : '测试连接'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Token 账本与限额', style: theme.textTheme.titleMedium),
                      ),
                      TextButton(
                        onPressed: () async {
                          await AiStorage.resetUsage();
                          setState(() => _usage = AiStorage.loadUsage());
                          SmartDialog.showToast('已清零 Token 统计');
                        },
                        child: const Text('清零'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: ratio),
                  const SizedBox(height: 8),
                  Text(
                    '今日已用：${_usage.todayTotal} / ${_config.dailyTokenLimit} tokens（请求 ${_usage.todayRequests} 次）',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '累计已用：${_usage.grandTotal} tokens（输入 ${_usage.totalPrompt} · 输出 ${_usage.totalCompletion} · 共 ${_usage.totalRequests} 次）',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _limitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '每日软上限（超出时提醒）',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _save(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('人设与词表管理', style: theme.textTheme.titleMedium),
                      ),
                      TextButton.icon(
                        onPressed: () => _editPersona(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('新建'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ..._config.personas.map((p) {
                    final selected = p.id == _config.activePersonaId;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: selected ? theme.colorScheme.primary : null,
                      ),
                      title: Text(p.name),
                      subtitle: Text(
                        p.systemPrompt,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        setState(() {
                          _config = _config.copyWith(activePersonaId: p.id);
                        });
                        _save(showToast: true);
                      },
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: () => _editPersona(p),
                          ),
                          if (_config.personas.length > 1)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () => _deletePersona(p),
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
