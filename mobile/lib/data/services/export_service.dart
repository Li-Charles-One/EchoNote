import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/models/recording.dart';
import 'wav_merger.dart';

enum ExportFormat {
  markdown('md', 'Markdown 完整笔记 (.md)'),
  plainText('txt', '纯文本文稿 (.txt)'),
  srt('srt', 'SRT 字幕 (.srt)'),
  audio('audio', '导出音频文件');

  const ExportFormat(this.code, this.label);
  final String code;
  final String label;
}

class ExportService {
  static String buildMarkdown(Recording rec) {
    final buf = StringBuffer();
    buf.writeln('# ${rec.title}');
    buf.writeln();
    buf.writeln(
      '- **录制时间**：${DateFormat('yyyy-MM-dd HH:mm').format(rec.createdAt)}',
    );
    buf.writeln('- **总时长**：${formatClock(rec.durationMs)}');
    if (rec.speakerCount > 0) {
      buf.writeln('- **识别说话人**：${rec.speakerCount} 位');
    }
    buf.writeln();

    if (rec.hasSummary) {
      buf.writeln('## AI 纪要');
      buf.writeln();
      buf.writeln(rec.summary!.trim());
      buf.writeln();
    }

    if (rec.bookmarks.isNotEmpty) {
      buf.writeln('## 重点打点');
      buf.writeln();
      for (final bm in rec.bookmarks) {
        buf.writeln('- `[${formatClock(bm.offsetMs)}]` ${bm.label}');
      }
      buf.writeln();
    }

    if (rec.utterances.isNotEmpty) {
      buf.writeln('## 转写文稿');
      buf.writeln();
      for (final utt in rec.utterances) {
        final spk = utt.speakerId != null
            ? '**${rec.displaySpeakerName(utt.speakerId)}** · '
            : '';
        buf.writeln('$spk`${formatClock(utt.startMs)}`');
        buf.writeln(utt.text);
        buf.writeln();
      }
    }
    return buf.toString();
  }

  static String buildPlainText(Recording rec) {
    final buf = StringBuffer();
    buf.writeln(rec.title);
    buf.writeln(
      '${DateFormat('yyyy-MM-dd HH:mm').format(rec.createdAt)} · ${formatClock(rec.durationMs)}',
    );
    buf.writeln();
    if (rec.hasSummary) {
      buf.writeln('【AI 纪要】');
      buf.writeln(rec.summary!.trim());
      buf.writeln();
    }
    if (rec.utterances.isNotEmpty) {
      buf.writeln('【转写文稿】');
      for (final utt in rec.utterances) {
        final spk = utt.speakerId != null
            ? '[${rec.displaySpeakerName(utt.speakerId)}] '
            : '';
        buf.writeln('[${formatClock(utt.startMs)}] $spk${utt.text}');
      }
    }
    return buf.toString();
  }

  static String buildSrt(Recording rec) {
    final buf = StringBuffer();
    for (var i = 0; i < rec.utterances.length; i++) {
      final utt = rec.utterances[i];
      final endMs = utt.endMs > utt.startMs ? utt.endMs : utt.startMs + 2000;
      final spk = utt.speakerId != null
          ? '${rec.displaySpeakerName(utt.speakerId)}: '
          : '';
      buf.writeln('${i + 1}');
      buf.writeln('${_srtTime(utt.startMs)} --> ${_srtTime(endMs)}');
      buf.writeln('$spk${utt.text}');
      buf.writeln();
    }
    return buf.toString();
  }

  Future<void> shareExport(Recording rec, ExportFormat format) async {
    final tmpDir = await getTemporaryDirectory();
    final safeName = _sanitizeFileName(rec.title);

    switch (format) {
      case ExportFormat.markdown:
        final file = File(p.join(tmpDir.path, '$safeName.md'));
        await file.writeAsString(buildMarkdown(rec));
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], subject: rec.title),
        );
      case ExportFormat.plainText:
        final file = File(p.join(tmpDir.path, '$safeName.txt'));
        await file.writeAsString(buildPlainText(rec));
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], subject: rec.title),
        );
      case ExportFormat.srt:
        if (rec.utterances.isEmpty) {
          throw StateError('暂无转写文稿，无法导出 SRT 字幕');
        }
        final file = File(p.join(tmpDir.path, '$safeName.srt'));
        await file.writeAsString(buildSrt(rec));
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], subject: rec.title),
        );
      case ExportFormat.audio:
        final validFiles = rec.segments
            .map((s) => s.filePath)
            .where((path) => File(path).existsSync())
            .toList();
        if (validFiles.isEmpty) {
          throw StateError('未找到本地音频文件');
        }
        if (rec.format == RecordingFormat.wav16k) {
          final merged = await WavMerger.mergeWavFiles(
            validFiles,
            p.join(tmpDir.path, '$safeName.wav'),
          );
          await SharePlus.instance.share(
            ShareParams(files: [XFile(merged.path)], subject: rec.title),
          );
        } else if (validFiles.length == 1) {
          final copy = await File(validFiles.first).copy(
            p.join(tmpDir.path, '$safeName.${rec.format.extension}'),
          );
          await SharePlus.instance.share(
            ShareParams(files: [XFile(copy.path)], subject: rec.title),
          );
        } else {
          await SharePlus.instance.share(
            ShareParams(
              files: validFiles.map(XFile.new).toList(),
              subject: '${rec.title}（共 ${validFiles.length} 个音频分片）',
            ),
          );
        }
    }
  }

  static String formatClock(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 359999);
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:'
          '${m.toString().padLeft(2, '0')}:'
          '${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static String formatFullClock(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 359999);
    final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  static String _srtTime(int ms) {
    final safe = ms < 0 ? 0 : ms;
    final h = (safe ~/ 3600000).toString().padLeft(2, '0');
    final m = ((safe % 3600000) ~/ 60000).toString().padLeft(2, '0');
    final s = ((safe % 60000) ~/ 1000).toString().padLeft(2, '0');
    final rem = (safe % 1000).toString().padLeft(3, '0');
    return '$h:$m:$s,$rem';
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|\n\r]+'), '_')
        .trim();
    return cleaned.isEmpty ? 'EchoNote_Recording' : cleaned;
  }
}
