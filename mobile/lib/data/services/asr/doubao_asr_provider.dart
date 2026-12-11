import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/models/app_settings.dart';
import '../../../domain/models/recording.dart';
import '../wav_merger.dart';
import 'asr_provider.dart';

/// Doubao File ASR 2.0 (`volc.seedasr.auc`) client.
/// Uses verified inline base64 submission + async polling and optional
/// two-pass speaker calibration (`ssd_version: "200"`).
class DoubaoAsrProvider implements AsrProvider {
  DoubaoAsrProvider({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final Uuid _uuid = const Uuid();

  static const _baseUrl = 'https://openspeech.bytedance.com/api/v3/auc/bigmodel/';
  static const _resourceId = 'volc.seedasr.auc';
  // Keep raw file <= 68MB so base64 (~91MB) stays safely below the 100MB inline cap.
  static const _maxRawBytesPerBatch = 68 * 1024 * 1024;
  static const _pollInterval = Duration(seconds: 2);

  @override
  String get id => 'doubao_asr_2';

  @override
  String get displayName => '豆包录音文件识别 2.0';

  @override
  Future<List<AsrUtteranceDraft>> transcribe({
    required Recording recording,
    required AppSettings settings,
    AsrProgressCallback? onProgress,
  }) async {
    final apiKey = settings.doubaoApiKey.trim();
    if (apiKey.isEmpty) {
      throw const AsrException('请先在设置页填写豆包 API Key（DOUBAO_API_KEY）');
    }

    final validSegments = recording.segments
        .where((s) => File(s.filePath).existsSync())
        .toList();
    if (validSegments.isEmpty) {
      throw const AsrException('未找到本地录音文件');
    }

    final batches = await _prepareBatches(
      recording: recording,
      segments: validSegments,
    );

    final allResults = <AsrUtteranceDraft>[];
    try {
      for (var i = 0; i < batches.length; i++) {
        final batch = batches[i];
        final prefix = batches.length > 1 ? '[${i + 1}/${batches.length}] ' : '';
        final fileBytes = await batch.file.readAsBytes();
        final b64 = base64Encode(fileBytes);
        final format = batch.formatExt;

        onProgress?.call('$prefix正在提交豆包 2.0 文本识别…');
        final pass1 = await _runSinglePass(
          apiKey: apiKey,
          b64Audio: b64,
          format: format,
          language: settings.doubaoLanguage,
          durationMs: batch.durationMs,
          requestOptions: const {
            'enable_itn': true,
            'enable_punc': true,
          },
          onPollProgress: (sec) =>
              onProgress?.call('$prefix豆包 2.0 文本转写中（已等待 ${sec}s）…'),
        );

        var mergedPass = pass1;
        if (settings.enableSpeakerDiarization && pass1.isNotEmpty) {
          onProgress?.call('$prefix正在进行豆包 2.0 说话人区分…');
          final pass2 = await _runSinglePass(
            apiKey: apiKey,
            b64Audio: b64,
            format: format,
            language: settings.doubaoLanguage,
            durationMs: batch.durationMs,
            requestOptions: const {
              'enable_itn': true,
              'enable_punc': true,
              'enable_speaker_info': true,
              'ssd_version': '200',
            },
            onPollProgress: (sec) =>
                onProgress?.call('$prefix说话人区分计算中（已等待 ${sec}s）…'),
          );
          mergedPass = _mergeSpeakerPass(pass1, pass2);
        }

        for (final utt in mergedPass) {
          allResults.add(
            AsrUtteranceDraft(
              startMs: utt.startMs + batch.offsetMs,
              endMs: utt.endMs + batch.offsetMs,
              text: utt.text,
              speakerId: utt.speakerId,
            ),
          );
        }
      }
    } finally {
      for (final b in batches) {
        if (b.isTemp && b.file.existsSync()) {
          try {
            await b.file.delete();
          } catch (_) {}
        }
      }
    }

    return allResults;
  }

  Future<List<_AudioBatch>> _prepareBatches({
    required Recording recording,
    required List<AudioSegment> segments,
  }) async {
    if (recording.format != RecordingFormat.wav16k) {
      // M4A segments are sent sequentially per segment
      var offset = 0;
      final out = <_AudioBatch>[];
      for (final seg in segments) {
        out.add(
          _AudioBatch(
            file: File(seg.filePath),
            formatExt: recording.format.extension,
            offsetMs: offset,
            durationMs: seg.durationMs,
            isTemp: false,
          ),
        );
        offset += seg.durationMs;
      }
      return out;
    }

    // For WAV 16kHz, group adjacent segments up to 68MB and merge cleanly so
    // speaker labels stay consistent across the entire meeting (~35 min per batch).
    Directory? tmpDir;
    final batches = <_AudioBatch>[];
    var group = <AudioSegment>[];
    var groupBytes = 0;
    var groupStartOffset = 0;
    var runningOffset = 0;

    Future<void> flushGroup() async {
      if (group.isEmpty) return;
      final groupDuration = group.fold<int>(0, (s, e) => s + e.durationMs);
      if (group.length == 1) {
        batches.add(
          _AudioBatch(
            file: File(group.first.filePath),
            formatExt: 'wav',
            offsetMs: groupStartOffset,
            durationMs: groupDuration,
            isTemp: false,
          ),
        );
      } else {
        tmpDir ??= await getTemporaryDirectory();
        final mergedPath = p.join(
          tmpDir!.path,
          'doubao_batch_${_uuid.v4()}.wav',
        );
        final mergedFile = await WavMerger.mergeWavFiles(
          group.map((e) => e.filePath).toList(),
          mergedPath,
        );
        batches.add(
          _AudioBatch(
            file: mergedFile,
            formatExt: 'wav',
            offsetMs: groupStartOffset,
            durationMs: groupDuration,
            isTemp: true,
          ),
        );
      }
      group = <AudioSegment>[];
      groupBytes = 0;
    }

    for (final seg in segments) {
      final segSize = File(seg.filePath).lengthSync();
      if (group.isNotEmpty && groupBytes + segSize > _maxRawBytesPerBatch) {
        await flushGroup();
        groupStartOffset = runningOffset;
      }
      if (group.isEmpty) {
        groupStartOffset = runningOffset;
      }
      group.add(seg);
      groupBytes += segSize;
      runningOffset += seg.durationMs;
    }
    await flushGroup();
    return batches;
  }

  Future<List<AsrUtteranceDraft>> _runSinglePass({
    required String apiKey,
    required String b64Audio,
    required String format,
    required String language,
    required int durationMs,
    required Map<String, Object?> requestOptions,
    void Function(int waitedSeconds)? onPollProgress,
  }) async {
    final requestId = _uuid.v4();
    final audioPayload = <String, Object?>{
      'data': b64Audio,
      'format': format,
    };
    if (language == 'zh') {
      audioPayload['language'] = 'zh-CN';
    } else if (language == 'en') {
      audioPayload['language'] = 'en-US';
    }

    final submitRes = await _postDoubao(
      path: 'submit',
      apiKey: apiKey,
      requestId: requestId,
      body: {
        'audio': audioPayload,
        'request': {
          'model_name': 'bigmodel',
          'show_utterances': true,
          ...requestOptions,
        },
      },
    );

    if (submitRes.statusCode != '20000000') {
      if (format == 'm4a') {
        throw AsrException(
          '豆包 2.0 提交失败 [${submitRes.statusCode}]：${submitRes.statusMessage}。'
          '提示：豆包 2.0 推荐使用 WAV 16kHz 格式直传，请在设置页切换录音格式。',
        );
      }
      throw AsrException(
        '豆包 2.0 提交失败 [${submitRes.statusCode}]：${submitRes.statusMessage}',
      );
    }

    final maxWaitSec = ((durationMs / 1000) * 0.4).ceil().clamp(180, 3600);
    final startedAt = DateTime.now();

    while (true) {
      await Future<void>.delayed(_pollInterval);
      final waitedSec = DateTime.now().difference(startedAt).inSeconds;
      onPollProgress?.call(waitedSec);

      final pollRes = await _postDoubao(
        path: 'query',
        apiKey: apiKey,
        requestId: requestId,
        body: const {},
      );

      if (pollRes.statusCode == '20000000') {
        final result = pollRes.body['result'] as Map<String, dynamic>?;
        final rawUtts = (result?['utterances'] as List?) ?? const [];
        return _parseUtterances(rawUtts);
      }
      if (pollRes.statusCode == '20000003') {
        // Silent / no speech detected
        return const [];
      }
      if (pollRes.statusCode != '20000001' &&
          pollRes.statusCode != '20000002') {
        throw AsrException(
          '豆包 2.0 识别失败 [${pollRes.statusCode}]：${pollRes.statusMessage}',
        );
      }
      if (waitedSec >= maxWaitSec) {
        throw AsrException('豆包 2.0 识别超时（超过 ${maxWaitSec}s）');
      }
    }
  }

  Future<({String statusCode, String statusMessage, Map<String, dynamic> body})>
  _postDoubao({
    required String path,
    required String apiKey,
    required String requestId,
    required Map<String, Object?> body,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final resp = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'X-Api-Key': apiKey,
            'X-Api-Resource-Id': _resourceId,
            'X-Api-Request-Id': requestId,
            'X-Api-Sequence': '-1',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 90));

    if (resp.statusCode >= 400) {
      throw AsrException(
        '豆包 API HTTP ${resp.statusCode}：${resp.body.length > 200 ? resp.body.substring(0, 200) : resp.body}',
      );
    }

    final apiCode = resp.headers['x-api-status-code'] ?? '';
    final apiMsg = resp.headers['x-api-message'] ?? '';
    Map<String, dynamic> parsed = {};
    if (resp.body.trim().isNotEmpty) {
      try {
        parsed = jsonDecode(resp.body) as Map<String, dynamic>;
      } catch (_) {}
    }
    return (statusCode: apiCode, statusMessage: apiMsg, body: parsed);
  }

  List<AsrUtteranceDraft> _parseUtterances(List<dynamic> rawList) {
    final out = <AsrUtteranceDraft>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final text = (item['text'] as String?)?.trim() ?? '';
      if (text.isEmpty) continue;
      final startMs = (item['start_time'] as num?)?.round() ?? 0;
      final endMs = (item['end_time'] as num?)?.round() ?? startMs;
      final additions = item['additions'] as Map<String, dynamic>?;
      final rawSpeaker = additions?['speaker']?.toString().trim();
      final speakerId =
          rawSpeaker != null && rawSpeaker.isNotEmpty ? 'S$rawSpeaker' : null;
      out.add(
        AsrUtteranceDraft(
          startMs: startMs,
          endMs: endMs,
          text: text,
          speakerId: speakerId,
        ),
      );
    }
    return out;
  }

  /// Combines Pass 1 text precision with Pass 2 speaker diarization labels
  /// and restores any overlapping cut-in utterances Pass 1 missed.
  static List<AsrUtteranceDraft> _mergeSpeakerPass(
    List<AsrUtteranceDraft> pass1,
    List<AsrUtteranceDraft> pass2,
  ) {
    int overlap(AsrUtteranceDraft a, AsrUtteranceDraft b) {
      final start = a.startMs > b.startMs ? a.startMs : b.startMs;
      final end = a.endMs < b.endMs ? a.endMs : b.endMs;
      return end > start ? end - start : 0;
    }

    final merged = <AsrUtteranceDraft>[];
    for (final u in pass1) {
      AsrUtteranceDraft? best;
      var bestOverlap = 0;
      for (final s in pass2) {
        final ov = overlap(u, s);
        if (ov > bestOverlap) {
          bestOverlap = ov;
          best = s;
        }
      }
      merged.add(
        AsrUtteranceDraft(
          startMs: u.startMs,
          endMs: u.endMs,
          text: u.text,
          speakerId: best?.speakerId ?? u.speakerId,
        ),
      );
    }

    for (final s in pass2) {
      final hasOverlap = pass1.any((u) => overlap(s, u) > 0);
      if (!hasOverlap) {
        merged.add(s);
      }
    }

    merged.sort((a, b) => a.startMs.compareTo(b.startMs));
    return merged;
  }
}

class _AudioBatch {
  const _AudioBatch({
    required this.file,
    required this.formatExt,
    required this.offsetMs,
    required this.durationMs,
    required this.isTemp,
  });

  final File file;
  final String formatExt;
  final int offsetMs;
  final int durationMs;
  final bool isTemp;
}
