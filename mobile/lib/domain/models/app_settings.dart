import 'recording.dart';

/// Top-level separation between Cloud External APIs and On-Device Local Models.
enum TranscriptionMode {
  cloudApi('外部云端 API', '联网调用豆包 2.0 / OpenAI 等接口，高精度且支持说话人区分'),
  localModel('本机离线模型', '音频完全留在手机本地，不联网、无 API 费用（下版开放下载）');

  const TranscriptionMode(this.label, this.subtitle);
  final String label;
  final String subtitle;

  static TranscriptionMode fromName(String? name) {
    return TranscriptionMode.values.firstWhere(
      (e) => e.name == name,
      orElse: () => TranscriptionMode.cloudApi,
    );
  }
}

enum AsrProviderType {
  doubao('豆包 2.0', '中文强、支持超长音频与双通道说话人区分'),
  mimo('小米 MiMo', 'mimo-v2.5-asr 极速识别，同 Key 可搭 v2.6 大模型'),
  openaiCompatible('OpenAI 兼容', '支持 Whisper / gpt-4o-transcribe / 自定义中转站');

  const AsrProviderType(this.label, this.subtitle);
  final String label;
  final String subtitle;

  static AsrProviderType fromName(String? name) {
    return AsrProviderType.values.firstWhere(
      (e) => e.name == name,
      orElse: () => AsrProviderType.doubao,
    );
  }
}

enum SummaryTemplate {
  meeting('会议纪要', '提炼议题、关键结论与行动待办，并尽量在要点中标注 [MM:SS] 时间戳。'),
  brief('核心摘要', '用 3~5 条极简要点高度浓缩整段录音的核心信息。'),
  interview('访谈观点', '按受访者或主题梳理核心观点、原话金句与洞察。'),
  polish('口语润色', '保留原意，去除口水词与重复起头，整理成通顺的书面文章。');

  const SummaryTemplate(this.label, this.instruction);
  final String label;
  final String instruction;
}

class AppSettings {
  const AppSettings({
    this.transcriptionMode = TranscriptionMode.cloudApi,
    this.asrProvider = AsrProviderType.doubao,
    this.doubaoApiKey = '',
    this.doubaoLanguage = 'auto',
    this.enableSpeakerDiarization = true,
    this.mimoBaseUrl = 'https://api.xiaomimimo.com/v1',
    this.mimoApiKey = '',
    this.mimoAsrModel = 'mimo-v2.5-asr',
    this.openaiAsrBaseUrl = 'https://api.openai.com/v1',
    this.openaiAsrApiKey = '',
    this.openaiAsrModel = 'whisper-1',
    this.llmBaseUrl = 'https://api.openai.com/v1',
    this.llmApiKey = '',
    this.llmModel = 'gpt-4o-mini',
    this.recordingFormat = RecordingFormat.wav16k,
    this.segmentMinutes = 5,
    this.syncServerUrl = '',
    this.syncToken = '',
  });

  final TranscriptionMode transcriptionMode;
  final AsrProviderType asrProvider;
  final String doubaoApiKey;
  final String doubaoLanguage; // auto | zh | en
  final bool enableSpeakerDiarization;

  final String mimoBaseUrl;
  final String mimoApiKey;
  final String mimoAsrModel;

  final String openaiAsrBaseUrl;
  final String openaiAsrApiKey;
  final String openaiAsrModel;

  final String llmBaseUrl;
  final String llmApiKey;
  final String llmModel;

  final RecordingFormat recordingFormat;
  final int segmentMinutes;

  // Reserved for Step 2 lightweight sync
  final String syncServerUrl;
  final String syncToken;

  bool get isDoubaoConfigured => doubaoApiKey.trim().isNotEmpty;

  bool get isMimoConfigured =>
      mimoBaseUrl.trim().isNotEmpty && mimoApiKey.trim().isNotEmpty;

  bool get isOpenAiAsrConfigured =>
      openaiAsrBaseUrl.trim().isNotEmpty && openaiAsrApiKey.trim().isNotEmpty;

  bool get hasAsrConfigured {
    if (transcriptionMode == TranscriptionMode.localModel) return false;
    return switch (asrProvider) {
      AsrProviderType.doubao => isDoubaoConfigured,
      AsrProviderType.mimo => isMimoConfigured,
      AsrProviderType.openaiCompatible => isOpenAiAsrConfigured,
    };
  }

  bool get hasLlmConfigured =>
      llmBaseUrl.trim().isNotEmpty && llmApiKey.trim().isNotEmpty;

  String get activeEngineShortLabel {
    if (transcriptionMode == TranscriptionMode.localModel) {
      return '本机模型（待开放）';
    }
    return switch (asrProvider) {
      AsrProviderType.doubao => isDoubaoConfigured ? '豆包 2.0 就绪' : '待配豆包',
      AsrProviderType.mimo => isMimoConfigured ? 'MiMo 就绪' : '待配 MiMo',
      AsrProviderType.openaiCompatible =>
        isOpenAiAsrConfigured ? 'OpenAI 就绪' : '待配 OpenAI',
    };
  }

  AppSettings copyWith({
    TranscriptionMode? transcriptionMode,
    AsrProviderType? asrProvider,
    String? doubaoApiKey,
    String? doubaoLanguage,
    bool? enableSpeakerDiarization,
    String? mimoBaseUrl,
    String? mimoApiKey,
    String? mimoAsrModel,
    String? openaiAsrBaseUrl,
    String? openaiAsrApiKey,
    String? openaiAsrModel,
    String? llmBaseUrl,
    String? llmApiKey,
    String? llmModel,
    RecordingFormat? recordingFormat,
    int? segmentMinutes,
    String? syncServerUrl,
    String? syncToken,
  }) => AppSettings(
    transcriptionMode: transcriptionMode ?? this.transcriptionMode,
    asrProvider: asrProvider ?? this.asrProvider,
    doubaoApiKey: doubaoApiKey ?? this.doubaoApiKey,
    doubaoLanguage: doubaoLanguage ?? this.doubaoLanguage,
    enableSpeakerDiarization:
        enableSpeakerDiarization ?? this.enableSpeakerDiarization,
    mimoBaseUrl: mimoBaseUrl ?? this.mimoBaseUrl,
    mimoApiKey: mimoApiKey ?? this.mimoApiKey,
    mimoAsrModel: mimoAsrModel ?? this.mimoAsrModel,
    openaiAsrBaseUrl: openaiAsrBaseUrl ?? this.openaiAsrBaseUrl,
    openaiAsrApiKey: openaiAsrApiKey ?? this.openaiAsrApiKey,
    openaiAsrModel: openaiAsrModel ?? this.openaiAsrModel,
    llmBaseUrl: llmBaseUrl ?? this.llmBaseUrl,
    llmApiKey: llmApiKey ?? this.llmApiKey,
    llmModel: llmModel ?? this.llmModel,
    recordingFormat: recordingFormat ?? this.recordingFormat,
    segmentMinutes: segmentMinutes ?? this.segmentMinutes,
    syncServerUrl: syncServerUrl ?? this.syncServerUrl,
    syncToken: syncToken ?? this.syncToken,
  );
}
