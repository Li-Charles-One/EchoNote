import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../data/services/api_connectivity_service.dart';
import '../../../../domain/models/app_settings.dart';
import '../../../../domain/models/recording.dart';
import '../../../core/app_controller.dart';
import '../../../core/design_tokens.dart';

/// Ultra-clean, self-explanatory Settings screen strictly separating:
/// 1) External Cloud APIs (Doubao 2.0 / Xiaomi MiMo / OpenAI-compatible + live test)
/// 2) On-Device Local Models (completely isolated, zero network)
/// 3) Recording & Background Protection
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AppSettings _draft;
  late final TextEditingController _doubaoKeyCtrl;
  late final TextEditingController _mimoBaseCtrl;
  late final TextEditingController _mimoKeyCtrl;
  late final TextEditingController _mimoModelCtrl;
  late final TextEditingController _openaiBaseCtrl;
  late final TextEditingController _openaiKeyCtrl;
  late final TextEditingController _openaiModelCtrl;
  late final TextEditingController _llmBaseCtrl;
  late final TextEditingController _llmKeyCtrl;
  late final TextEditingController _llmModelCtrl;

  bool _batteryExempt = true;
  bool _obscureKeys = true;
  bool _testingAsr = false;
  ConnectivityResult? _asrTestResult;
  bool _testingLlm = false;
  ConnectivityResult? _llmTestResult;

  @override
  void initState() {
    super.initState();
    _draft = widget.controller.settings;
    _doubaoKeyCtrl = TextEditingController(text: _draft.doubaoApiKey);
    _mimoBaseCtrl = TextEditingController(text: _draft.mimoBaseUrl);
    _mimoKeyCtrl = TextEditingController(text: _draft.mimoApiKey);
    _mimoModelCtrl = TextEditingController(text: _draft.mimoAsrModel);
    _openaiBaseCtrl = TextEditingController(text: _draft.openaiAsrBaseUrl);
    _openaiKeyCtrl = TextEditingController(text: _draft.openaiAsrApiKey);
    _openaiModelCtrl = TextEditingController(text: _draft.openaiAsrModel);
    _llmBaseCtrl = TextEditingController(text: _draft.llmBaseUrl);
    _llmKeyCtrl = TextEditingController(text: _draft.llmApiKey);
    _llmModelCtrl = TextEditingController(text: _draft.llmModel);
    _checkBatteryStatus();
  }

  Future<void> _checkBatteryStatus() async {
    final exempt = await widget.controller.foregroundService
        .isIgnoringBatteryOptimizations();
    if (mounted) setState(() => _batteryExempt = exempt);
  }

  @override
  void dispose() {
    _doubaoKeyCtrl.dispose();
    _mimoBaseCtrl.dispose();
    _mimoKeyCtrl.dispose();
    _mimoModelCtrl.dispose();
    _openaiBaseCtrl.dispose();
    _openaiKeyCtrl.dispose();
    _openaiModelCtrl.dispose();
    _llmBaseCtrl.dispose();
    _llmKeyCtrl.dispose();
    _llmModelCtrl.dispose();
    super.dispose();
  }

  AppSettings _collectDraft() => _draft.copyWith(
    doubaoApiKey: _doubaoKeyCtrl.text.trim(),
    mimoBaseUrl: _mimoBaseCtrl.text.trim(),
    mimoApiKey: _mimoKeyCtrl.text.trim(),
    mimoAsrModel: _mimoModelCtrl.text.trim(),
    openaiAsrBaseUrl: _openaiBaseCtrl.text.trim(),
    openaiAsrApiKey: _openaiKeyCtrl.text.trim(),
    openaiAsrModel: _openaiModelCtrl.text.trim(),
    llmBaseUrl: _llmBaseCtrl.text.trim(),
    llmApiKey: _llmKeyCtrl.text.trim(),
    llmModel: _llmModelCtrl.text.trim(),
  );

  Future<void> _testAsr() async {
    setState(() {
      _testingAsr = true;
      _asrTestResult = null;
    });
    final res = await widget.controller.connectivityService.testActiveAsr(
      _collectDraft(),
    );
    if (mounted) {
      setState(() {
        _testingAsr = false;
        _asrTestResult = res;
      });
    }
  }

  Future<void> _testLlm() async {
    final current = _collectDraft();
    setState(() {
      _testingLlm = true;
      _llmTestResult = null;
    });
    final res = await widget.controller.connectivityService.testOpenAiCompatible(
      baseUrl: current.llmBaseUrl,
      apiKey: current.llmApiKey,
      label: 'AI 纪要大模型',
    );
    if (mounted) {
      setState(() {
        _testingLlm = false;
        _llmTestResult = res;
      });
    }
  }

  Future<void> _save() async {
    await widget.controller.updateSettings(_collectDraft());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('已保存'),
          duration: Duration(milliseconds: 1500),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, 94),
        ),
      );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isCloud = _draft.transcriptionMode == TranscriptionMode.cloudApi;
    final doubaoReady = _doubaoKeyCtrl.text.trim().isNotEmpty;
    final mimoReady = _mimoKeyCtrl.text.trim().isNotEmpty;
    final openaiReady = _openaiKeyCtrl.text.trim().isNotEmpty;
    final llmReady = _llmKeyCtrl.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: EchoColors.background,
      appBar: AppBar(
        title: const Text('设置'),
        actions: [
          IconButton(
            icon: Icon(
              _obscureKeys
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
            ),
            tooltip: _obscureKeys ? '显示 Key' : '隐藏 Key',
            onPressed: () => setState(() => _obscureKeys = !_obscureKeys),
          ),
          TextButton(
            onPressed: _save,
            child: const Text(
              '保存',
              style: TextStyle(
                color: EchoColors.text,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          EchoMetrics.screenGutter,
          8,
          EchoMetrics.screenGutter,
          40,
        ),
        children: [
          // TOP-LEVEL SEPARATION: External Cloud API vs On-Device Local Model
          Container(
            height: 42,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFE5E7EB),
              borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
            ),
            child: Row(
              children: [
                _ModeTab(
                  icon: Icons.cloud_outlined,
                  label: '外部 API',
                  selected: isCloud,
                  onTap: () => setState(() {
                    _draft = _draft.copyWith(
                      transcriptionMode: TranscriptionMode.cloudApi,
                    );
                    _asrTestResult = null;
                  }),
                ),
                _ModeTab(
                  icon: Icons.smartphone_outlined,
                  label: '本机模型',
                  selected: !isCloud,
                  onTap: () => setState(() {
                    _draft = _draft.copyWith(
                      transcriptionMode: TranscriptionMode.localModel,
                    );
                    _asrTestResult = null;
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (isCloud) ...[
            // EXTERNAL CLOUD ASR CARD
            const _SectionLabel('语音转文字 · 外部 API'),
            _WhiteCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ProviderPill(
                          label: '豆包 2.0',
                          ready: doubaoReady,
                          selected: _draft.asrProvider == AsrProviderType.doubao,
                          onTap: () => setState(() {
                            _draft = _draft.copyWith(
                              asrProvider: AsrProviderType.doubao,
                            );
                            _asrTestResult = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ProviderPill(
                          label: '小米 MiMo',
                          ready: mimoReady,
                          selected: _draft.asrProvider == AsrProviderType.mimo,
                          onTap: () => setState(() {
                            _draft = _draft.copyWith(
                              asrProvider: AsrProviderType.mimo,
                            );
                            _asrTestResult = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ProviderPill(
                          label: 'OpenAI',
                          ready: openaiReady,
                          selected: _draft.asrProvider ==
                              AsrProviderType.openaiCompatible,
                          onTap: () => setState(() {
                            _draft = _draft.copyWith(
                              asrProvider: AsrProviderType.openaiCompatible,
                            );
                            _asrTestResult = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_draft.asrProvider == AsrProviderType.doubao) ...[
                    _Field(
                      label: 'API Key',
                      controller: _doubaoKeyCtrl,
                      hint: 'DOUBAO_API_KEY',
                      obscure: _obscureKeys,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text('语种', style: EchoTextStyles.body),
                        const Spacer(),
                        _MiniChoiceRow<String>(
                          value: _draft.doubaoLanguage,
                          options: const [
                            ('auto', '自动'),
                            ('zh', '中文'),
                            ('en', '英文'),
                          ],
                          onChanged: (v) => setState(
                            () => _draft = _draft.copyWith(doubaoLanguage: v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('区分说话人', style: EchoTextStyles.body),
                        const Spacer(),
                        Switch.adaptive(
                          value: _draft.enableSpeakerDiarization,
                          activeTrackColor: EchoColors.islandSurface,
                          onChanged: (v) => setState(
                            () => _draft = _draft.copyWith(
                              enableSpeakerDiarization: v,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else if (_draft.asrProvider == AsrProviderType.mimo) ...[
                    Row(
                      children: [
                        const Text('线路', style: EchoTextStyles.body),
                        const Spacer(),
                        _MiniChoiceRow<String>(
                          value: _mimoBaseCtrl.text.contains('token-plan-cn')
                              ? 'cn'
                              : 'official',
                          options: const [
                            ('official', '官方'),
                            ('cn', 'CN 套餐'),
                          ],
                          onChanged: (v) => setState(() {
                            _mimoBaseCtrl.text = v == 'cn'
                                ? 'https://token-plan-cn.xiaomimimo.com/v1'
                                : 'https://api.xiaomimimo.com/v1';
                            _asrTestResult = null;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _Field(
                      label: '接口地址',
                      controller: _mimoBaseCtrl,
                      hint: 'https://api.xiaomimimo.com/v1',
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    _Field(
                      label: 'API Key',
                      controller: _mimoKeyCtrl,
                      hint: 'MIMO_API_KEY',
                      obscure: _obscureKeys,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    _Field(
                      label: '模型',
                      controller: _mimoModelCtrl,
                      hint: 'mimo-v2.5-asr',
                    ),
                  ] else ...[
                    _Field(
                      label: '接口地址',
                      controller: _openaiBaseCtrl,
                      hint: 'https://api.openai.com/v1',
                    ),
                    const SizedBox(height: 12),
                    _Field(
                      label: 'API Key',
                      controller: _openaiKeyCtrl,
                      hint: 'sk-...',
                      obscure: _obscureKeys,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    _Field(
                      label: '模型',
                      controller: _openaiModelCtrl,
                      hint: 'whisper-1 / gpt-4o-transcribe',
                    ),
                  ],
                  const SizedBox(height: 14),
                  _TestRow(
                    testing: _testingAsr,
                    result: _asrTestResult,
                    onTest: _testAsr,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // EXTERNAL LLM SUMMARY CARD
            Row(
              children: [
                const _SectionLabel('AI 纪要 · 外部大模型（可选）'),
                const Spacer(),
                _StatusDotText(ready: llmReady, readyText: '已配置', idleText: '未配置'),
              ],
            ),
            _WhiteCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _PresetChip(
                        label: 'DeepSeek',
                        active: _llmBaseCtrl.text.contains('deepseek'),
                        onTap: () => setState(() {
                          _llmBaseCtrl.text = 'https://api.deepseek.com/v1';
                          _llmModelCtrl.text = 'deepseek-chat';
                          _llmTestResult = null;
                        }),
                      ),
                      _PresetChip(
                        label: mimoReady ? 'MiMo Flash · 同Key' : 'MiMo Flash',
                        active: _llmBaseCtrl.text.contains('xiaomimimo') &&
                            _llmModelCtrl.text.contains('flash'),
                        onTap: () => setState(() {
                          final mimoUrl = _mimoBaseCtrl.text.trim();
                          _llmBaseCtrl.text = mimoUrl.isNotEmpty
                              ? mimoUrl
                              : 'https://api.xiaomimimo.com/v1';
                          if (mimoReady) {
                            _llmKeyCtrl.text = _mimoKeyCtrl.text.trim();
                          }
                          _llmModelCtrl.text = 'mimo-v2.6-flash';
                          _llmTestResult = null;
                        }),
                      ),
                      _PresetChip(
                        label: 'MiMo Pro',
                        active: _llmBaseCtrl.text.contains('xiaomimimo') &&
                            _llmModelCtrl.text.contains('pro'),
                        onTap: () => setState(() {
                          final mimoUrl = _mimoBaseCtrl.text.trim();
                          _llmBaseCtrl.text = mimoUrl.isNotEmpty
                              ? mimoUrl
                              : 'https://api.xiaomimimo.com/v1';
                          if (mimoReady) {
                            _llmKeyCtrl.text = _mimoKeyCtrl.text.trim();
                          }
                          _llmModelCtrl.text = 'mimo-v2.6-pro';
                          _llmTestResult = null;
                        }),
                      ),
                      if (openaiReady)
                        _PresetChip(
                          label: '同上方 OpenAI',
                          active: false,
                          onTap: () => setState(() {
                            _llmBaseCtrl.text = _openaiBaseCtrl.text.trim();
                            _llmKeyCtrl.text = _openaiKeyCtrl.text.trim();
                            _llmTestResult = null;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    label: '接口地址',
                    controller: _llmBaseCtrl,
                    hint: 'https://api.deepseek.com/v1',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    label: 'API Key',
                    controller: _llmKeyCtrl,
                    hint: 'sk-...',
                    obscure: _obscureKeys,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    label: '模型',
                    controller: _llmModelCtrl,
                    hint: 'deepseek-chat / mimo-v2.6-flash',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  _TestRow(
                    testing: _testingLlm,
                    result: _llmTestResult,
                    onTest: _testLlm,
                  ),
                ],
              ),
            ),
          ] else ...[
            // STRICTLY ISOLATED ON-DEVICE LOCAL MODELS VIEW
            const _SectionLabel('本机离线模型 · 完全不联网'),
            _WhiteCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _LocalModelRow(
                    name: 'SenseVoice 中文极速',
                    meta: '230 MB · 离线',
                  ),
                  const Divider(height: 22, color: EchoColors.border),
                  const _LocalModelRow(
                    name: 'Whisper Small 多语种',
                    meta: '240 MB · 离线',
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: EchoColors.text,
                        side: const BorderSide(color: EchoColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            EchoMetrics.radiusPill,
                          ),
                        ),
                      ),
                      onPressed: () => setState(
                        () => _draft = _draft.copyWith(
                          transcriptionMode: TranscriptionMode.cloudApi,
                        ),
                      ),
                      child: const Text('切换回外部 API'),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),

          // RECORDING & KEEP-ALIVE CARD
          const _SectionLabel('录音'),
          _WhiteCard(
            child: Column(
              children: [
                Row(
                  children: [
                    const Text('格式', style: EchoTextStyles.body),
                    const Spacer(),
                    _MiniChoiceRow<RecordingFormat>(
                      value: _draft.recordingFormat,
                      options: const [
                        (RecordingFormat.wav16k, 'WAV 通用'),
                        (RecordingFormat.m4a, 'M4A 省空间'),
                      ],
                      onChanged: (v) => setState(
                        () => _draft = _draft.copyWith(recordingFormat: v),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, color: EchoColors.border),
                Row(
                  children: [
                    const Text('自动分段', style: EchoTextStyles.body),
                    const Spacer(),
                    _MiniChoiceRow<int>(
                      value: _draft.segmentMinutes,
                      options: const [
                        (3, '3分'),
                        (5, '5分'),
                        (10, '10分'),
                      ],
                      onChanged: (v) => setState(
                        () => _draft = _draft.copyWith(segmentMinutes: v),
                      ),
                    ),
                  ],
                ),
                if (Platform.isAndroid) ...[
                  const Divider(height: 24, color: EchoColors.border),
                  Row(
                    children: [
                      const Text('后台防杀', style: EchoTextStyles.body),
                      const SizedBox(width: 8),
                      _StatusDotText(
                        ready: _batteryExempt,
                        readyText: '已允许',
                        idleText: '建议开启',
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () async {
                          await widget.controller.foregroundService
                              .requestIgnoreBatteryOptimizations();
                          await Future<void>.delayed(
                            const Duration(milliseconds: 400),
                          );
                          await _checkBatteryStatus();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: EchoColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(
                              EchoMetrics.radiusPill,
                            ),
                          ),
                          child: Text(
                            _batteryExempt ? '查看' : '去开启',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: EchoColors.text,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: double.infinity,
          decoration: BoxDecoration(
            color: selected ? EchoColors.islandSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? EchoColors.islandText : EchoColors.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color:
                      selected ? EchoColors.islandText : EchoColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderPill extends StatelessWidget {
  const _ProviderPill({
    required this.label,
    required this.ready,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool ready;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 40,
        decoration: BoxDecoration(
          color: selected ? EchoColors.islandSurface : EchoColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: ready
                    ? EchoColors.statusSynced
                    : (selected
                          ? EchoColors.islandTextMuted
                          : EchoColors.textSubtle),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? EchoColors.islandText : EchoColors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? EchoColors.islandSurface : EchoColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? EchoColors.islandText : EchoColors.text,
          ),
        ),
      ),
    );
  }
}

class _LocalModelRow extends StatelessWidget {
  const _LocalModelRow({required this.name, required this.meta});

  final String name;
  final String meta;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: EchoTextStyles.cardTitle),
              const SizedBox(height: 2),
              Text(meta, style: EchoTextStyles.caption),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: EchoColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
          ),
          child: const Text(
            '即将开放',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: EchoColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniChoiceRow<T> extends StatelessWidget {
  const _MiniChoiceRow({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          GestureDetector(
            onTap: () => onChanged(options[i].$1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: value == options[i].$1
                    ? EchoColors.islandSurface
                    : EchoColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
              ),
              child: Text(
                options[i].$2,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: value == options[i].$1
                      ? EchoColors.islandText
                      : EchoColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TestRow extends StatelessWidget {
  const _TestRow({
    required this.testing,
    required this.result,
    required this.onTest,
  });

  final bool testing;
  final ConnectivityResult? result;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: testing ? null : onTest,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: EchoColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(EchoMetrics.radiusPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (testing)
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: EchoColors.text,
                    ),
                  )
                else
                  const Icon(Icons.bolt_rounded, size: 15, color: EchoColors.text),
                const SizedBox(width: 4),
                Text(
                  testing ? '测试中…' : '测试连接',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: EchoColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (result != null)
          Expanded(
            child: Text(
              result!.message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: result!.ok
                    ? EchoColors.statusSynced
                    : EchoColors.statusError,
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusDotText extends StatelessWidget {
  const _StatusDotText({
    required this.ready,
    required this.readyText,
    required this.idleText,
  });

  final bool ready;
  final String readyText;
  final String idleText;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: ready ? EchoColors.statusSynced : EchoColors.statusBookmark,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          ready ? readyText : idleText,
          style: EchoTextStyles.caption,
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(title, style: EchoTextStyles.caption),
    );
  }
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: EchoColors.surface,
        borderRadius: BorderRadius.circular(EchoMetrics.radiusCard),
      ),
      child: child,
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: EchoTextStyles.caption),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: false,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 14, color: EchoColors.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: EchoColors.textSubtle,
            ),
            filled: true,
            fillColor: EchoColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}
