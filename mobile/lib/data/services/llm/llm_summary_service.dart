import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../domain/models/app_settings.dart';
import '../../../domain/models/recording.dart';

class LlmSummaryService {
  LlmSummaryService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<String> generateSummary({
    required Recording recording,
    required SummaryTemplate template,
    required AppSettings settings,
  }) async {
    final baseUrl = settings.llmBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final apiKey = settings.llmApiKey.trim();
    final model = settings.llmModel.trim().isEmpty
        ? 'gpt-4o-mini'
        : settings.llmModel.trim();

    if (baseUrl.isEmpty || apiKey.isEmpty) {
      throw StateError('请先在设置页填写大模型（LLM）的 Base URL 和 API Key');
    }
    if (recording.utterances.isEmpty) {
      throw StateError('请先完成语音转文字，再生成 AI 纪要');
    }

    final endpoint = baseUrl.endsWith('/chat/completions')
        ? baseUrl
        : '$baseUrl/chat/completions';

    final transcriptBuffer = StringBuffer();
    for (final utt in recording.utterances) {
      final ts = _mmss(utt.startMs);
      final spk = utt.speakerId != null
          ? '${recording.displaySpeakerName(utt.speakerId)}：'
          : '';
      transcriptBuffer.writeln('[$ts] $spk${utt.text}');
    }

    final bookmarksBuffer = StringBuffer();
    if (recording.bookmarks.isNotEmpty) {
      bookmarksBuffer.writeln('\n用户在录音过程中手动标记的重点时刻：');
      for (final bm in recording.bookmarks) {
        bookmarksBuffer.writeln('- [${_mmss(bm.offsetMs)}] ${bm.label}');
      }
    }

    final systemPrompt =
        '你是一个极简、精准、克制的中文录音整理助手。'
        '严格依据提供的转写原文整理内容，绝不编造原文没有提及的事实或数字。'
        '输出简洁清晰的 Markdown，尽量在关键结论或待办末尾标注原音频时间戳（格式严格为 [MM:SS]）。';

    final userPrompt = '''
录音标题：${recording.title}
整理模式：${template.label}
要求：${template.instruction}
$bookmarksBuffer

以下是带时间戳的转写原文：
${transcriptBuffer.toString()}
''';

    final resp = await _client
        .post(
          Uri.parse(endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode({
            'model': model,
            'temperature': 0.3,
            'messages': [
              {'role': 'system', 'content': systemPrompt},
              {'role': 'user', 'content': userPrompt},
            ],
          }),
        )
        .timeout(const Duration(seconds: 120));

    if (resp.statusCode >= 400) {
      throw StateError(
        'LLM 摘要生成失败（HTTP ${resp.statusCode}）：${resp.body.length > 220 ? resp.body.substring(0, 220) : resp.body}',
      );
    }

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List?;
    if (choices == null || choices.isEmpty) {
      throw StateError('LLM 返回内容为空');
    }
    final content =
        ((choices.first as Map)['message'] as Map?)?['content']?.toString().trim() ??
        '';
    if (content.isEmpty) {
      throw StateError('LLM 返回摘要为空');
    }
    return content;
  }

  static String _mmss(int ms) {
    final sec = ms ~/ 1000;
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
