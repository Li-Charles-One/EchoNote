import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../../domain/models/app_settings.dart';
import '../../../domain/models/recording.dart';
import 'asr_provider.dart';

/// OpenAI-compatible `/audio/transcriptions` adapter.
/// Works with Whisper (`whisper-1`), `gpt-4o-transcribe`, `gpt-4o-transcribe-diarize`,
/// Groq Whisper, or any OpenAI-compatible relay endpoint.
class OpenAiAsrProvider implements AsrProvider {
  OpenAiAsrProvider({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  String get id => 'openai_compatible';

  @override
  String get displayName => 'OpenAI 兼容接口';

  @override
  Future<List<AsrUtteranceDraft>> transcribe({
    required Recording recording,
    required AppSettings settings,
    AsrProgressCallback? onProgress,
  }) async {
    final baseUrl = settings.openaiAsrBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final apiKey = settings.openaiAsrApiKey.trim();
    final model = settings.openaiAsrModel.trim().isEmpty
        ? 'whisper-1'
        : settings.openaiAsrModel.trim();

    if (baseUrl.isEmpty || apiKey.isEmpty) {
      throw const AsrException('请先在设置页填写 OpenAI 兼容接口的 Base URL 和 API Key');
    }

    final segments = recording.segments
        .where((s) => File(s.filePath).existsSync())
        .toList();
    if (segments.isEmpty) {
      throw const AsrException('未找到本地录音文件');
    }

    final endpoint = baseUrl.endsWith('/audio/transcriptions')
        ? baseUrl
        : '$baseUrl/audio/transcriptions';

    final out = <AsrUtteranceDraft>[];
    var offsetMs = 0;

    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      onProgress?.call(
        segments.length > 1
            ? '正在转写第 ${i + 1}/${segments.length} 段（$model）…'
            : '正在调用 $model 转写…',
      );

      final chunkUtterances = await _transcribeSingleFile(
        endpoint: endpoint,
        apiKey: apiKey,
        model: model,
        filePath: seg.filePath,
        fallbackDurationMs: seg.durationMs,
        language: settings.doubaoLanguage,
      );

      for (final u in chunkUtterances) {
        out.add(
          AsrUtteranceDraft(
            startMs: u.startMs + offsetMs,
            endMs: u.endMs + offsetMs,
            text: u.text,
            speakerId: u.speakerId,
          ),
        );
      }
      offsetMs += seg.durationMs;
    }

    return out;
  }

  Future<List<AsrUtteranceDraft>> _transcribeSingleFile({
    required String endpoint,
    required String apiKey,
    required String model,
    required String filePath,
    required int fallbackDurationMs,
    required String language,
  }) async {
    // Prefer verbose_json for segment timestamps; fall back to json if endpoint rejects it.
    final preferDiarize = model.contains('diarize');
    final formatOrder = preferDiarize
        ? ['diarized_json', 'verbose_json', 'json']
        : ['verbose_json', 'json'];

    String? lastError;
    for (final responseFormat in formatOrder) {
      final req = http.MultipartRequest('POST', Uri.parse(endpoint))
        ..headers['Authorization'] = 'Bearer $apiKey'
        ..fields['model'] = model
        ..fields['response_format'] = responseFormat;

      if (language == 'zh' || language == 'en') {
        req.fields['language'] = language;
      }

      req.files.add(
        await http.MultipartFile.fromPath(
          'file',
          filePath,
          filename: p.basename(filePath),
        ),
      );

      final streamed = await _client.send(req).timeout(
        const Duration(seconds: 240),
      );
      final resp = await http.Response.fromStream(streamed);

      if (resp.statusCode == 200) {
        return _parseResponse(resp.body, fallbackDurationMs);
      }

      lastError = 'HTTP ${resp.statusCode}: ${_extractErrorMessage(resp.body)}';
      // Retry with simpler response_format only on 400/422 format incompatibility
      if (resp.statusCode != 400 && resp.statusCode != 422) {
        throw AsrException('OpenAI 兼容接口失败：$lastError');
      }
    }

    throw AsrException('OpenAI 兼容接口失败：${lastError ?? "未知错误"}');
  }

  List<AsrUtteranceDraft> _parseResponse(String body, int fallbackDurationMs) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const AsrException('接口返回格式无法解析');
    }

    final segments = decoded['segments'];
    if (segments is List && segments.isNotEmpty) {
      final out = <AsrUtteranceDraft>[];
      for (final seg in segments) {
        if (seg is! Map<String, dynamic>) continue;
        final text = (seg['text'] as String?)?.trim() ?? '';
        if (text.isEmpty) continue;
        final startSec = (seg['start'] as num?)?.toDouble() ?? 0.0;
        final endSec = (seg['end'] as num?)?.toDouble() ?? startSec;
        final rawSpeaker = seg['speaker']?.toString().trim();
        out.add(
          AsrUtteranceDraft(
            startMs: (startSec * 1000).round(),
            endMs: (endSec * 1000).round(),
            text: text,
            speakerId: rawSpeaker != null && rawSpeaker.isNotEmpty
                ? rawSpeaker
                : null,
          ),
        );
      }
      if (out.isNotEmpty) return out;
    }

    final plainText = (decoded['text'] as String?)?.trim() ?? '';
    if (plainText.isEmpty) return const [];
    return [
      AsrUtteranceDraft(
        startMs: 0,
        endMs: fallbackDurationMs,
        text: plainText,
      ),
    ];
  }

  String _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map && err['message'] != null) {
          return err['message'].toString();
        }
        if (err != null) return err.toString();
      }
    } catch (_) {}
    return body.length > 220 ? body.substring(0, 220) : body;
  }
}
