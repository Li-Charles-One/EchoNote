import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/models/recording.dart';
import 'wav_merger.dart';

class LocalDatabase {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final path = p.join(dbDir, 'echonote.db');
    _db = await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE recordings (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            duration_ms INTEGER NOT NULL DEFAULT 0,
            format TEXT NOT NULL DEFAULT 'wav',
            status TEXT NOT NULL DEFAULT 'completed',
            segment_count INTEGER NOT NULL DEFAULT 0,
            summary TEXT,
            summary_template TEXT,
            error_message TEXT,
            speaker_names_json TEXT NOT NULL DEFAULT '{}',
            is_synced INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE audio_segments (
            id TEXT PRIMARY KEY,
            recording_id TEXT NOT NULL,
            seg_index INTEGER NOT NULL,
            file_path TEXT NOT NULL,
            duration_ms INTEGER NOT NULL DEFAULT 0,
            file_size_bytes INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (recording_id) REFERENCES recordings (id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_segments_recording ON audio_segments (recording_id, seg_index)',
        );

        await db.execute('''
          CREATE TABLE bookmarks (
            id TEXT PRIMARY KEY,
            recording_id TEXT NOT NULL,
            offset_ms INTEGER NOT NULL,
            label TEXT NOT NULL DEFAULT '',
            created_at INTEGER NOT NULL,
            FOREIGN KEY (recording_id) REFERENCES recordings (id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_bookmarks_recording ON bookmarks (recording_id, offset_ms)',
        );

        await db.execute('''
          CREATE TABLE transcript_utterances (
            id TEXT PRIMARY KEY,
            recording_id TEXT NOT NULL,
            utt_index INTEGER NOT NULL,
            start_ms INTEGER NOT NULL,
            end_ms INTEGER NOT NULL,
            speaker_id TEXT,
            text TEXT NOT NULL,
            FOREIGN KEY (recording_id) REFERENCES recordings (id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_utterances_recording ON transcript_utterances (recording_id, utt_index)',
        );
      },
    );
    return _db!;
  }

  Future<Directory> recordingDirectory(String recordingId) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'recordings', recordingId));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<List<Recording>> listRecordings() async {
    final db = await database;
    final rows = await db.query('recordings', orderBy: 'created_at DESC');
    if (rows.isEmpty) return [];

    final segRows = await db.query(
      'audio_segments',
      orderBy: 'seg_index ASC',
    );
    final bmRows = await db.query(
      'bookmarks',
      orderBy: 'offset_ms ASC',
    );
    final uttRows = await db.query(
      'transcript_utterances',
      orderBy: 'utt_index ASC',
    );

    final segByRec = <String, List<AudioSegment>>{};
    for (final r in segRows) {
      final seg = AudioSegment.fromMap(r);
      segByRec.putIfAbsent(seg.recordingId, () => []).add(seg);
    }
    final bmByRec = <String, List<Bookmark>>{};
    for (final r in bmRows) {
      final bm = Bookmark.fromMap(r);
      bmByRec.putIfAbsent(bm.recordingId, () => []).add(bm);
    }
    final uttByRec = <String, List<TranscriptUtterance>>{};
    for (final r in uttRows) {
      final utt = TranscriptUtterance.fromMap(r);
      uttByRec.putIfAbsent(utt.recordingId, () => []).add(utt);
    }

    return rows
        .map(
          (r) => Recording.fromMap(
            r,
            segments: segByRec[r['id']] ?? const [],
            bookmarks: bmByRec[r['id']] ?? const [],
            utterances: uttByRec[r['id']] ?? const [],
          ),
        )
        .toList();
  }

  Future<Recording?> getRecording(String id) async {
    final db = await database;
    final rows = await db.query(
      'recordings',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final segs = (await db.query(
      'audio_segments',
      where: 'recording_id = ?',
      whereArgs: [id],
      orderBy: 'seg_index ASC',
    )).map(AudioSegment.fromMap).toList();

    final bms = (await db.query(
      'bookmarks',
      where: 'recording_id = ?',
      whereArgs: [id],
      orderBy: 'offset_ms ASC',
    )).map(Bookmark.fromMap).toList();

    final utts = (await db.query(
      'transcript_utterances',
      where: 'recording_id = ?',
      whereArgs: [id],
      orderBy: 'utt_index ASC',
    )).map(TranscriptUtterance.fromMap).toList();

    return Recording.fromMap(
      rows.first,
      segments: segs,
      bookmarks: bms,
      utterances: utts,
    );
  }

  Future<void> upsertRecording(Recording recording) async {
    final db = await database;
    await db.insert(
      'recordings',
      recording.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateRecordingFields(
    String id,
    Map<String, Object?> fields,
  ) async {
    final db = await database;
    await db.update(
      'recordings',
      {
        ...fields,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> insertSegment(AudioSegment segment) async {
    final db = await database;
    await db.insert(
      'audio_segments',
      segment.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertBookmark(Bookmark bookmark) async {
    final db = await database;
    await db.insert(
      'bookmarks',
      bookmark.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateBookmarkLabel(String bookmarkId, String label) async {
    final db = await database;
    await db.update(
      'bookmarks',
      {'label': label},
      where: 'id = ?',
      whereArgs: [bookmarkId],
    );
  }

  Future<void> deleteBookmark(String bookmarkId) async {
    final db = await database;
    await db.delete('bookmarks', where: 'id = ?', whereArgs: [bookmarkId]);
  }

  Future<void> replaceTranscript(
    String recordingId,
    List<TranscriptUtterance> utterances,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'transcript_utterances',
        where: 'recording_id = ?',
        whereArgs: [recordingId],
      );
      for (final utt in utterances) {
        await txn.insert('transcript_utterances', utt.toMap());
      }
      await txn.update(
        'recordings',
        {
          'status': RecordingStatus.transcribed.name,
          'error_message': null,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [recordingId],
      );
    });
  }

  Future<void> updateSpeakerNames(
    String recordingId,
    Map<String, String> speakerNames,
  ) async {
    await updateRecordingFields(recordingId, {
      'speaker_names_json': jsonEncode(speakerNames),
    });
  }

  Future<void> deleteRecording(String id) async {
    final db = await database;
    await db.delete('recordings', where: 'id = ?', whereArgs: [id]);
    final dir = await recordingDirectory(id);
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }

  /// Crash recovery: finds any recordings left in `recording` state after sudden
  /// power loss / OS kill, indexes any valid audio files on disk, and promotes
  /// them cleanly to `completed` so zero captured segments are lost.
  Future<int> recoverInterruptedRecordings() async {
    final db = await database;
    final stuck = await db.query(
      'recordings',
      where: 'status = ?',
      whereArgs: [RecordingStatus.recording.name],
    );
    var recovered = 0;
    for (final row in stuck) {
      final recId = row['id'] as String;
      final existingSegs = (await db.query(
        'audio_segments',
        where: 'recording_id = ?',
        whereArgs: [recId],
        orderBy: 'seg_index ASC',
      )).map(AudioSegment.fromMap).toList();

      final knownPaths = existingSegs.map((s) => s.filePath).toSet();
      final dir = await recordingDirectory(recId);
      final format = RecordingFormat.fromCode(row['format'] as String?);
      var nextIndex = existingSegs.length;

      if (dir.existsSync()) {
        final diskFiles = dir
            .listSync()
            .whereType<File>()
            .where(
              (f) =>
                  f.path.endsWith('.wav') ||
                  f.path.endsWith('.m4a'),
            )
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

        for (final file in diskFiles) {
          if (knownPaths.contains(file.path)) continue;
          final size = file.lengthSync();
          if (size <= 44) continue;
          final estMs = format == RecordingFormat.wav16k
              ? (WavMerger.estimateWavDurationMs(file.path) ??
                    ((size - 44) / 32.0).round())
              : (size * 8 ~/ 64); // ~64kbps estimate for m4a
          if (estMs < 300) continue;
          final seg = AudioSegment(
            id: '${recId}_rec_$nextIndex',
            recordingId: recId,
            index: nextIndex,
            filePath: file.path,
            durationMs: estMs,
            fileSizeBytes: size,
            createdAt: file.lastModifiedSync(),
          );
          await insertSegment(seg);
          existingSegs.add(seg);
          nextIndex++;
        }
      }

      if (existingSegs.isEmpty) {
        await deleteRecording(recId);
        continue;
      }

      final totalMs = existingSegs.fold<int>(0, (s, e) => s + e.durationMs);
      await updateRecordingFields(recId, {
        'status': RecordingStatus.completed.name,
        'duration_ms': totalMs,
        'segment_count': existingSegs.length,
        'error_message': '已从上次异常中断中自动恢复 ${existingSegs.length} 个音频分片',
      });
      recovered++;
    }
    return recovered;
  }
}
