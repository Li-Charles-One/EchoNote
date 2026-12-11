import 'dart:io';
import 'dart:typed_data';

import 'package:echonote/data/services/export_service.dart';
import 'package:echonote/data/services/wav_merger.dart';
import 'package:echonote/domain/models/recording.dart';
import 'package:echonote/ui/core/design_tokens.dart';
import 'package:echonote/ui/core/island_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _buildTestPcmWav({int durationMs = 1000, int sampleRate = 16000}) {
  final byteRate = sampleRate * 2; // 16-bit mono
  final dataSize = (byteRate * durationMs) ~/ 1000;
  final totalSize = 44 + dataSize;
  final bytes = Uint8List(totalSize);
  final bd = ByteData.sublistView(bytes);

  void writeAscii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes[offset + i] = s.codeUnitAt(i);
    }
  }

  writeAscii(0, 'RIFF');
  bd.setUint32(4, totalSize - 8, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  bd.setUint32(16, 16, Endian.little); // PCM fmt chunk size
  bd.setUint16(20, 1, Endian.little); // PCM format
  bd.setUint16(22, 1, Endian.little); // mono
  bd.setUint32(24, sampleRate, Endian.little);
  bd.setUint32(28, byteRate, Endian.little);
  bd.setUint16(32, 2, Endian.little); // block align
  bd.setUint16(34, 16, Endian.little); // bits per sample
  writeAscii(36, 'data');
  bd.setUint32(40, dataSize, Endian.little);
  return bytes;
}

void main() {
  group('WavMerger', () {
    test('merges multiple 16kHz PCM WAV segments accurately', () async {
      final dir = await Directory.systemTemp.createTemp('echonote_wav_test_');
      try {
        final f1 = File('${dir.path}/seg_0001.wav');
        final f2 = File('${dir.path}/seg_0002.wav');
        await f1.writeAsBytes(_buildTestPcmWav(durationMs: 1200));
        await f2.writeAsBytes(_buildTestPcmWav(durationMs: 800));

        expect(WavMerger.estimateWavDurationMs(f1.path), 1200);
        expect(WavMerger.estimateWavDurationMs(f2.path), 800);

        final merged = await WavMerger.mergeWavFiles(
          [f1.path, f2.path],
          '${dir.path}/merged.wav',
        );
        expect(merged.existsSync(), isTrue);
        expect(WavMerger.estimateWavDurationMs(merged.path), 2000);
      } finally {
        await dir.delete(recursive: true);
      }
    });
  });

  group('ExportService', () {
    final sampleRec = Recording(
      id: 'rec-1',
      title: '产品二季度复盘会',
      createdAt: DateTime(2026, 12, 11, 14, 30),
      updatedAt: DateTime(2026, 12, 11, 15, 0),
      durationMs: 90000,
      format: RecordingFormat.wav16k,
      status: RecordingStatus.transcribed,
      segmentCount: 2,
      summary: '- 确定 Q2 发版节奏 [00:12]',
      speakerNames: const {'S1': '张总', 'S2': '我'},
      bookmarks: [
        Bookmark(
          id: 'bm-1',
          recordingId: 'rec-1',
          offsetMs: 45000,
          label: '核心性能指标',
          createdAt: DateTime(2026, 12, 11, 14, 31),
        ),
      ],
      utterances: const [
        TranscriptUtterance(
          id: 'u-1',
          recordingId: 'rec-1',
          index: 0,
          startMs: 12000,
          endMs: 18500,
          speakerId: 'S1',
          text: '今天对齐一下发版节奏。',
        ),
        TranscriptUtterance(
          id: 'u-2',
          recordingId: 'rec-1',
          index: 1,
          startMs: 45000,
          endMs: 52300,
          speakerId: 'S2',
          text: '分段防丢方案已经落地。',
        ),
      ],
    );

    test('renders Markdown with custom speaker names, summary, and bookmarks', () {
      final md = ExportService.buildMarkdown(sampleRec);
      expect(md, contains('# 产品二季度复盘会'));
      expect(md, contains('## AI 纪要'));
      expect(md, contains('## 重点打点'));
      expect(md, contains('`[00:45]` 核心性能指标'));
      expect(md, contains('**张总**'));
      expect(md, contains('**我**'));
    });

    test('renders valid SRT subtitle timing format', () {
      final srt = ExportService.buildSrt(sampleRec);
      expect(srt, contains('00:00:12,000 --> 00:00:18,500'));
      expect(srt, contains('张总: 今天对齐一下发版节奏。'));
      expect(srt, contains('00:00:45,000 --> 00:00:52,300'));
    });
  });

  group('Obsidian Island Widgets', () {
    testWidgets('renders tinted circle buttons and precision gauge cleanly', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildEchoTheme(),
          home: Scaffold(
            backgroundColor: EchoColors.islandSurface,
            body: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IslandTintedCircleButton(
                    icon: Icons.bookmark_rounded,
                    microLabel: '打点',
                    semanticLabel: '标记重点',
                    variant: IslandCircleVariant.bookmark,
                    onTap: () => tapped = true,
                  ),
                  const SizedBox(width: 16),
                  const PrecisionLevelGauge(
                    level: 0.72,
                    centerLabel: '1×',
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('打点'), findsOneWidget);
      expect(find.text('1×'), findsOneWidget);

      await tester.tap(find.text('打点'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });
  });
}
