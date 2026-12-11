import 'dart:io';

import '../../domain/models/recording.dart';
import '../services/local_database.dart';

class RecordingRepository {
  RecordingRepository({required LocalDatabase database})
    : _database = database;

  final LocalDatabase _database;

  Future<int> recoverInterrupted() => _database.recoverInterruptedRecordings();

  Future<List<Recording>> listAll() => _database.listRecordings();

  Future<Recording?> getById(String id) => _database.getRecording(id);

  Future<Directory> recordingDirectory(String recordingId) =>
      _database.recordingDirectory(recordingId);

  Future<void> create(Recording recording) =>
      _database.upsertRecording(recording);

  Future<void> addSegment(AudioSegment segment, {required int totalDurationMs}) async {
    await _database.insertSegment(segment);
    await _database.updateRecordingFields(segment.recordingId, {
      'duration_ms': totalDurationMs,
      'segment_count': segment.index + 1,
    });
  }

  Future<void> finalizeRecording(
    String recordingId, {
    required int totalDurationMs,
    required int segmentCount,
    String? title,
  }) async {
    final fields = <String, Object?>{
      'status': RecordingStatus.completed.name,
      'duration_ms': totalDurationMs,
      'segment_count': segmentCount,
      'error_message': null,
    };
    if (title != null && title.trim().isNotEmpty) {
      fields['title'] = title.trim();
    }
    await _database.updateRecordingFields(recordingId, fields);
  }

  Future<void> rename(String recordingId, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    await _database.updateRecordingFields(recordingId, {'title': trimmed});
  }

  Future<void> setStatus(
    String recordingId,
    RecordingStatus status, {
    String? errorMessage,
  }) async {
    await _database.updateRecordingFields(recordingId, {
      'status': status.name,
      'error_message': errorMessage,
    });
  }

  Future<void> saveTranscript(
    String recordingId,
    List<TranscriptUtterance> utterances,
  ) => _database.replaceTranscript(recordingId, utterances);

  Future<void> saveSummary(
    String recordingId, {
    required String summary,
    required String templateName,
  }) async {
    await _database.updateRecordingFields(recordingId, {
      'summary': summary,
      'summary_template': templateName,
    });
  }

  Future<void> renameSpeaker(
    String recordingId,
    Map<String, String> updatedSpeakerNames,
  ) => _database.updateSpeakerNames(recordingId, updatedSpeakerNames);

  Future<void> addBookmark(Bookmark bookmark) =>
      _database.insertBookmark(bookmark);

  Future<void> updateBookmarkLabel(String bookmarkId, String label) =>
      _database.updateBookmarkLabel(bookmarkId, label);

  Future<void> deleteBookmark(String bookmarkId) =>
      _database.deleteBookmark(bookmarkId);

  Future<void> delete(String recordingId) =>
      _database.deleteRecording(recordingId);
}
