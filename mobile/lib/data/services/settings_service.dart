import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/recording.dart';

class SettingsService {
  SettingsService({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secureStorage;

  static const _kTranscriptionMode = 'transcription_mode';
  static const _kAsrProvider = 'asr_provider';
  static const _kDoubaoLanguage = 'doubao_language';
  static const _kEnableSpeakers = 'enable_speakers';
  static const _kMimoBaseUrl = 'mimo_base_url';
  static const _kMimoAsrModel = 'mimo_asr_model';
  static const _kOpenaiAsrBaseUrl = 'openai_asr_base_url';
  static const _kOpenaiAsrModel = 'openai_asr_model';
  static const _kLlmBaseUrl = 'llm_base_url';
  static const _kLlmModel = 'llm_model';
  static const _kRecordingFormat = 'recording_format';
  static const _kSegmentMinutes = 'segment_minutes';
  static const _kSyncServerUrl = 'sync_server_url';

  static const _kSecDoubaoKey = 'sec_doubao_api_key';
  static const _kSecMimoKey = 'sec_mimo_api_key';
  static const _kSecOpenaiAsrKey = 'sec_openai_asr_api_key';
  static const _kSecLlmKey = 'sec_llm_api_key';
  static const _kSecSyncToken = 'sec_sync_token';

  Future<String> _readSecret(SharedPreferences prefs, String key) async {
    try {
      final val = await _secureStorage.read(key: key);
      if (val != null && val.isNotEmpty) return val;
    } catch (_) {}
    final plain = prefs.getString('fallback_$key');
    if (plain != null && plain.isNotEmpty) return plain;
    return '';
  }

  Future<void> _writeSecret(
    SharedPreferences prefs,
    String key,
    String value,
  ) async {
    try {
      await _secureStorage.write(key: key, value: value);
      await prefs.remove('fallback_$key');
    } catch (_) {
      await prefs.setString('fallback_$key', value);
    }
  }

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      transcriptionMode: TranscriptionMode.fromName(
        prefs.getString(_kTranscriptionMode),
      ),
      asrProvider: AsrProviderType.fromName(prefs.getString(_kAsrProvider)),
      doubaoApiKey: await _readSecret(prefs, _kSecDoubaoKey),
      doubaoLanguage: prefs.getString(_kDoubaoLanguage) ?? 'auto',
      enableSpeakerDiarization: prefs.getBool(_kEnableSpeakers) ?? true,
      mimoBaseUrl:
          prefs.getString(_kMimoBaseUrl) ?? 'https://api.xiaomimimo.com/v1',
      mimoApiKey: await _readSecret(prefs, _kSecMimoKey),
      mimoAsrModel: prefs.getString(_kMimoAsrModel) ?? 'mimo-v2.5-asr',
      openaiAsrBaseUrl:
          prefs.getString(_kOpenaiAsrBaseUrl) ?? 'https://api.openai.com/v1',
      openaiAsrApiKey: await _readSecret(prefs, _kSecOpenaiAsrKey),
      openaiAsrModel: prefs.getString(_kOpenaiAsrModel) ?? 'whisper-1',
      llmBaseUrl: prefs.getString(_kLlmBaseUrl) ?? 'https://api.openai.com/v1',
      llmApiKey: await _readSecret(prefs, _kSecLlmKey),
      llmModel: prefs.getString(_kLlmModel) ?? 'gpt-4o-mini',
      recordingFormat: RecordingFormat.fromCode(
        prefs.getString(_kRecordingFormat),
      ),
      segmentMinutes: prefs.getInt(_kSegmentMinutes) ?? 5,
      syncServerUrl: prefs.getString(_kSyncServerUrl) ?? '',
      syncToken: await _readSecret(prefs, _kSecSyncToken),
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTranscriptionMode, settings.transcriptionMode.name);
    await prefs.setString(_kAsrProvider, settings.asrProvider.name);
    await prefs.setString(_kDoubaoLanguage, settings.doubaoLanguage);
    await prefs.setBool(_kEnableSpeakers, settings.enableSpeakerDiarization);
    await prefs.setString(_kMimoBaseUrl, settings.mimoBaseUrl.trim());
    await prefs.setString(_kMimoAsrModel, settings.mimoAsrModel.trim());
    await prefs.setString(_kOpenaiAsrBaseUrl, settings.openaiAsrBaseUrl.trim());
    await prefs.setString(_kOpenaiAsrModel, settings.openaiAsrModel.trim());
    await prefs.setString(_kLlmBaseUrl, settings.llmBaseUrl.trim());
    await prefs.setString(_kLlmModel, settings.llmModel.trim());
    await prefs.setString(_kRecordingFormat, settings.recordingFormat.extension);
    await prefs.setInt(_kSegmentMinutes, settings.segmentMinutes);
    await prefs.setString(_kSyncServerUrl, settings.syncServerUrl.trim());

    await _writeSecret(prefs, _kSecDoubaoKey, settings.doubaoApiKey.trim());
    await _writeSecret(prefs, _kSecMimoKey, settings.mimoApiKey.trim());
    await _writeSecret(
      prefs,
      _kSecOpenaiAsrKey,
      settings.openaiAsrApiKey.trim(),
    );
    await _writeSecret(prefs, _kSecLlmKey, settings.llmApiKey.trim());
    await _writeSecret(prefs, _kSecSyncToken, settings.syncToken.trim());
  }
}
