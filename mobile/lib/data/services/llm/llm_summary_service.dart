import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../domain/models/app_settings.dart';
import '../../../domain/models/recording.dart';

class LlmSummaryResult {
  const LlmSummaryResult({
    required this.content,
    this.cacheHitTokens = 0,
    this.cacheMissTokens = 0,
  });

  final String content;
  final int cacheHitTokens;
  final int cacheMissTokens;

  bool get hasCacheHit => cacheHitTokens > 0;
}

/// OpenAI-compatible LLM summarization client optimized for DeepSeek
/// Automatic Context / Prefix Caching (90% input discount on repeated prefixes).
///
/// Message ordering strictly puts immutable content FIRST:
///   1. Constant system prompt
///   2. Immutable transcript block (identical byte-for-byte across templates)
///   3. Dynamic tail message (bookmarks + chosen template instruction)
class LlmSummaryService {
  LlmSummaryService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _systemPrompt =
      '你是一个极简、精准、克制的中文录音整理助手。'
      '严格依据提供的转写原文整理内容，绝不编造原文没有提及的事实或数字。'
      '输出简洁清晰的 Markdown，尽量在关键结论或待办末尾标注原音频时间戳（格式严格为 [MM:SS]）。';

  Future<LlmSummaryResult> generateSummary({
    required Recording recording,
    required SummaryTemplate template,
    required AppSettings settings,
  }) async {
    final baseUrl = settings.llmBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final apiKey = settings.llmApiKey.trim();
    final model = settings.llmModel.trim().isEmpty
        ? 'deepseek-chat'
        : settings.llmModel.trim();

    if (baseUrl.isEmpty || apiKey.isEmpty) {
      throw StateError('请先在设置页填写 AI 纪要大模型的接口地址与 API Key');
    }
    if (recording.utterances.isEmpty) {
      throw StateError('请先完成语音转文字，再生成 AI 纪要');
    }

    final endpoint = baseUrl.endsWith('/chat/completions')
        ? baseUrl
        : '$baseUrl/chat/completions';

    // Message 1: strictly immutable prefix for this recording -> maximizes DeepSeek prefix cache hits
    final transcriptPrefix = StringBuffer()
      ..writeln('录音标题：${recording.title}')
      ..writeln('以下是带时间戳的完整转写原文：');
    for (final utt in recording.utterances) {
      final ts = _mmss(utt.startMs);
      final spk = utt.speakerId != null
          ? '${recording.displaySpeakerName(utt.speakerId)}：'
          : '';
      transcriptPrefix.writeln('[$ts] $spk${utt.text}');
    }

    // Message 2: compact dynamic suffix (template + bookmarks)
    final dynamicTask = StringBuffer();
    if (recording.bookmarks.isNotEmpty) {
      dynamicTask.writeln('用户标记的重点时刻：');
      for (final bm in recording.bookmarks) {
        dynamicTask.writeln('- [${_mmss(bm.offsetMs)}] ${bm.label}');
      }
      dynamicTask.writeln();
    }
    dynamicTask
      ..writeln('请按以下模式整理上面的录音原文：')
      ..writeln('模式：${template.label}')
      ..writeln('要求：${template.instruction}');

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
              {'role': 'system', 'content': _systemPrompt},
              {
                'role': 'user',
                'content':
                    '${transcriptPrefix.toString()}\n---\n${dynamicTask.toString()}',
              },
            ],
          }),
        )
        .timeout(const Duration(seconds: 120));

    if (resp.statusCode >= 400) {
      throw StateError(
        'AI 纪要生成失败（HTTP ${resp.statusCode}）：${resp.body.length > 220 ? resp.body.substring(0, 220) : resp.body}',
      );
    }

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List?;
    if (choices == null || choices.isEmpty) {
      throw StateError('模型返回内容为空');
    }
    final content =
        ((choices.first as Map)['message'] as Map?)?['content']
            ?.toString()
            .trim() ??
        '';
    if (content.isEmpty) {
      throw StateError('模型返回摘要为空');
    }

    final usage = decoded['usage'] as Map<String, dynamic>?;
    final promptDetails =
        usage?['prompt_tokens_details'] as Map<String, dynamic>?;
    final hitTokens =
        (usage?['prompt_cache_hit_tokens'] as num?)?.toInt() ??
        (promptDetails?['cached_tokens'] as num?)?.toInt() ??
        0;
    final missTokens =
        (usage?['prompt_cache_miss_tokens'] as num?)?.toInt() ?? 0;

    return LlmSummaryResult(
      content: content,
      cacheHitTokens: hitTokens,
      cacheMissTokens: missTokens,
    );
  }

  static String _mmss(int ms) {
    final sec = ms ~/ 1000;
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
