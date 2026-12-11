import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../domain/models/app_settings.dart';
import '../../../domain/models/recording.dart';
import 'asr_provider.dart';

/// Xiaomi MiMo ASR (`mimo-v2.5-asr`) adapter.
/// Uses `/chat/completions` with a single `input_audio` part (no text parts,
/// as the MiMo gateway injects its own ASR prompt).
class MimoAsrProvider implements AsrProvider {
  MimoAsrProvider({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  String get id => 'xiaomi_mimo_asr';

  @override
  String get displayName => '小米 MiMo (v2.5-asr)';

  @override
  Future<List<AsrUtteranceDraft>> transcribe({
    required Recording recording,
    required AppSettings settings,
    AsrProgressCallback? onProgress,
  }) async {
    final baseUrl = settings.mimoBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final apiKey = settings.mimoApiKey.trim();
    final model = settings.mimoAsrModel.trim().isEmpty
        ? 'mimo-v2.5-asr'
        : settings.mimoAsrModel.trim();

    if (baseUrl.isEmpty || apiKey.isEmpty) {
      throw const AsrException('请先在设置页填写小米 MiMo 的接口地址与 API Key');
    }

    final segments = recording.segments
        .where((s) => File(s.filePath).existsSync())
        .toList();
    if (segments.isEmpty) {
      throw const AsrException('未找到本地录音文件');
    }

    final endpoint = baseUrl.endsWith('/chat/completions')
        ? baseUrl
        : '$baseUrl/chat/completions';

    final out = <AsrUtteranceDraft>[];
    var offsetMs = 0;

    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      onProgress?.call(
        segments.length > 1
            ? '正在用小米 MiMo 转写第 ${i + 1}/${segments.length} 段…'
            : '正在调用小米 MiMo ($model) 转写…',
      );

      final bytes = await File(seg.filePath).readAsBytes();
      final b64 = base64Encode(bytes);
      final format = recording.format.extension; // wav or m4a

      final resp = await _client
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
              'api-key': apiKey,
            },
            body: jsonEncode({
              'model': model,
              'messages': [
                {
                  'role': 'user',
                  'content': [
                    {
                      'type': 'input_audio',
                      'input_audio': {
                        'data': b64,
                        'format': format,
                      },
                    },
                  ],
                },
              ],
            }),
          )
          .timeout(const Duration(seconds: 180));

      final bodyText = utf8.decode(resp.bodyBytes, allowMalformed: true);
      if (resp.statusCode >= 400) {
        throw AsrException(
          '小米 MiMo 转写失败（HTTP ${resp.statusCode}）：${_extractError(bodyText)}',
        );
      }

      final decoded = jsonDecode(bodyText) as Map<String, dynamic>;
      final choices = decoded['choices'] as List?;
      final text = (choices != null && choices.isNotEmpty)
          ? (((choices.first as Map)['message'] as Map?)?['content']
                  ?.toString()
                  .trim() ??
              '')
          : '';

      if (text.isNotEmpty) {
        out.addAll(_splitIntoTimedSentences(text, offsetMs, seg.durationMs));
      }
      offsetMs += seg.durationMs;
    }

    return out;
  }

  /// Distributes segment timestamps proportionally across natural sentence breaks
  /// so MiMo transcripts stay comfortable to read and clickable to seek.
  static List<AsrUtteranceDraft> _splitIntoTimedSentences(
    String text,
    int segmentStartMs,
    int segmentDurationMs,
  ) {
    final matches = RegExp(r'[^。！？!?\n]+[。！？!?]*').allMatches(text);
    final pieces = matches
        .map((m) => m.group(0)?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();

    if (pieces.isEmpty) return const [];
    if (pieces.length == 1 || segmentDurationMs <= 0) {
      return [
        AsrUtteranceDraft(
          startMs: segmentStartMs,
          endMs: segmentStartMs + segmentDurationMs,
          text: pieces.join(),
        ),
      ];
    }

    final totalChars = pieces.fold<int>(0, (sum, s) => sum + s.length);
    final out = <AsrUtteranceDraft>[];
    var cursorChars = 0;
    for (final s in pieces) {
      final startMs = segmentStartMs +
          ((cursorChars / totalChars) * segmentDurationMs).round();
      cursorChars += s.length;
      final endMs = segmentStartMs +
          ((cursorChars / totalChars) * segmentDurationMs).round();
      out.add(
        AsrUtteranceDraft(
          startMs: startMs,
          endMs: endMs > startMs ? endMs : startMs + 500,
          text: s,
        ),
      );
    }
    return out;
  }

  String _extractError(String body) {
    try {
      final d = jsonDecode(body);
      if (d is Map && d['error'] is Map) {
        final e = d['error'] as Map;
        return (e['param'] ?? e['message'] ?? body).toString();
      }
    } catch (_) {}
    return body.length > 200 ? body.substring(0, 200) : body;
  }
}
