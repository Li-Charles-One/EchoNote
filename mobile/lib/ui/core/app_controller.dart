import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../data/repositories/recording_repository.dart';
import '../../data/services/api_connectivity_service.dart';
import '../../data/services/asr/asr_provider.dart';
import '../../data/services/asr/doubao_asr_provider.dart';
import '../../data/services/asr/mimo_asr_provider.dart';
import '../../data/services/asr/openai_asr_provider.dart';
import '../../data/services/export_service.dart';
import '../../data/services/foreground_service.dart';
import '../../data/services/llm/llm_summary_service.dart';
import '../../data/services/local_database.dart';
import '../../data/services/segmented_recorder_service.dart';
import '../../data/services/settings_service.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/recording.dart';

enum LibraryFilter {
  all('全部'),
  transcribed('已转写'),
  bookmarked('打点');

  const LibraryFilter(this.label);
  final String label;
}

/// Root MVVM state coordinator for EchoNote.
class AppController extends ChangeNotifier {
  AppController({
    LocalDatabase? database,
    SettingsService? settingsService,
    ForegroundRecordingService? foregroundService,
    ApiConnectivityService? connectivityService,
    DoubaoAsrProvider? doubaoAsr,
    MimoAsrProvider? mimoAsr,
    OpenAiAsrProvider? openAiAsr,
    LlmSummaryService? llmService,
    ExportService? exportService,
  }) : _settingsService = settingsService ?? SettingsService(),
       foregroundService = foregroundService ?? ForegroundRecordingService(),
       connectivityService = connectivityService ?? ApiConnectivityService(),
       _doubaoAsr = doubaoAsr ?? DoubaoAsrProvider(),
       _mimoAsr = mimoAsr ?? MimoAsrProvider(),
       _openAiAsr = openAiAsr ?? OpenAiAsrProvider(),
       _llmService = llmService ?? LlmSummaryService(),
       _exportService = exportService ?? ExportService() {
    final db = database ?? LocalDatabase();
    repository = RecordingRepository(database: db);
    recorder = SegmentedRecorderService(
      repository: repository,
      foregroundService: this.foregroundService,
    );
    recorder.addListener(_onRecorderChanged);
  }

  late final RecordingRepository repository;
  late final SegmentedRecorderService recorder;
  final ForegroundRecordingService foregroundService;
  final ApiConnectivityService connectivityService;
  final SettingsService _settingsService;
  final DoubaoAsrProvider _doubaoAsr;
  final MimoAsrProvider _mimoAsr;
  final OpenAiAsrProvider _openAiAsr;
  final LlmSummaryService _llmService;
  final ExportService _exportService;
  final Uuid _uuid = const Uuid();

  bool _initialized = false;
  bool get initialized => _initialized;

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  List<Recording> _recordings = const [];
  List<Recording> get allRecordings => _recordings;

  LibraryFilter _filter = LibraryFilter.all;
  LibraryFilter get filter => _filter;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  int _recoveredCount = 0;
  int get recoveredCount => _recoveredCount;

  final Map<String, String> _transcriptionProgress = {};
  final Set<String> _summarizingIds = {};

  String? transcriptionProgressOf(String id) => _transcriptionProgress[id];
  bool isTranscribing(String id) => _transcriptionProgress.containsKey(id);
  bool isSummarizing(String id) => _summarizingIds.contains(id);

  List<Recording> get filteredRecordings {
    final q = _searchQuery.trim().toLowerCase();
    return _recordings.where((rec) {
      // Hide actively-recording stub until finalized or keep hidden from idle list
      if (rec.id == recorder.snapshot.recordingId && recorder.snapshot.isActive) {
        return false;
      }
      final matchFilter = switch (_filter) {
        LibraryFilter.all => true,
        LibraryFilter.transcribed => rec.hasTranscript,
        LibraryFilter.bookmarked => rec.hasBookmarks,
      };
      if (!matchFilter) return false;
      if (q.isEmpty) return true;
      if (rec.title.toLowerCase().contains(q)) return true;
      if ((rec.summary ?? '').toLowerCase().contains(q)) return true;
      if (rec.speakerNames.values.any((s) => s.toLowerCase().contains(q))) {
        return true;
      }
      if (rec.bookmarks.any((b) => b.label.toLowerCase().contains(q))) {
        return true;
      }
      if (rec.utterances.any((u) => u.text.toLowerCase().contains(q))) {
        return true;
      }
      return false;
    }).toList();
  }

  void _onRecorderChanged() {
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _settings = await _settingsService.load();
    _recoveredCount = await repository.recoverInterrupted();
    _recordings = await repository.listAll();
    _initialized = true;
    notifyListeners();
  }

  void clearRecoveredBanner() {
    if (_recoveredCount == 0) return;
    _recoveredCount = 0;
    notifyListeners();
  }

  Future<void> refreshRecordings() async {
    _recordings = await repository.listAll();
    notifyListeners();
  }

  void setFilter(LibraryFilter next) {
    if (_filter == next) return;
    _filter = next;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings next) async {
    _settings = next;
    await _settingsService.save(next);
    notifyListeners();
  }

  Future<String> startRecording() async {
    final id = await recorder.startNewRecording(_settings);
    await refreshRecordings();
    return id;
  }

  Future<String?> finishRecording() async {
    final id = await recorder.stopAndSave();
    await refreshRecordings();
    return id;
  }

  Recording? findRecording(String id) {
    for (final rec in _recordings) {
      if (rec.id == id) return rec;
    }
    return null;
  }

  Future<void> renameRecording(String id, String title) async {
    await repository.rename(id, title);
    await refreshRecordings();
  }

  Future<void> deleteRecording(String id) async {
    await repository.delete(id);
    await refreshRecordings();
  }

  Future<void> addBookmarkToRecording(
    String recordingId, {
    required int offsetMs,
    required String label,
  }) async {
    final bm = Bookmark(
      id: _uuid.v4(),
      recordingId: recordingId,
      offsetMs: offsetMs,
      label: label.trim().isEmpty ? '重点时刻' : label.trim(),
      createdAt: DateTime.now(),
    );
    await repository.addBookmark(bm);
    await refreshRecordings();
  }

  Future<void> updateBookmarkLabel(String bookmarkId, String label) async {
    await repository.updateBookmarkLabel(bookmarkId, label);
    await refreshRecordings();
  }

  Future<void> deleteBookmark(String bookmarkId) async {
    await repository.deleteBookmark(bookmarkId);
    await refreshRecordings();
  }

  Future<void> renameSpeaker(
    String recordingId,
    String speakerId,
    String newName,
  ) async {
    final rec = findRecording(recordingId) ?? await repository.getById(recordingId);
    if (rec == null) return;
    final nextMap = Map<String, String>.from(rec.speakerNames);
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      nextMap.remove(speakerId);
    } else {
      nextMap[speakerId] = trimmed;
    }
    await repository.renameSpeaker(recordingId, nextMap);
    await refreshRecordings();
  }

  AsrProvider get activeAsrProvider => switch (_settings.asrProvider) {
    AsrProviderType.doubao => _doubaoAsr,
    AsrProviderType.mimo => _mimoAsr,
    AsrProviderType.openaiCompatible => _openAiAsr,
  };

  Future<void> transcribeRecording(String recordingId) async {
    if (_transcriptionProgress.containsKey(recordingId)) return;
    if (_settings.transcriptionMode == TranscriptionMode.localModel) {
      throw const AsrException('当前为本机离线模型模式（下版开放下载），请先切换回外部云端 API');
    }
    final rec = findRecording(recordingId) ?? await repository.getById(recordingId);
    if (rec == null) throw StateError('未找到该录音');

    _transcriptionProgress[recordingId] = '正在准备音频分片…';
    await repository.setStatus(recordingId, RecordingStatus.transcribing);
    await refreshRecordings();

    try {
      final drafts = await activeAsrProvider.transcribe(
        recording: rec,
        settings: _settings,
        onProgress: (msg) {
          _transcriptionProgress[recordingId] = msg;
          notifyListeners();
        },
      );

      final utterances = <TranscriptUtterance>[];
      for (var i = 0; i < drafts.length; i++) {
        final d = drafts[i];
        utterances.add(
          TranscriptUtterance(
            id: _uuid.v4(),
            recordingId: recordingId,
            index: i,
            startMs: d.startMs,
            endMs: d.endMs,
            speakerId: d.speakerId,
            text: d.text,
          ),
        );
      }

      if (utterances.isEmpty) {
        await repository.setStatus(
          recordingId,
          RecordingStatus.completed,
          errorMessage: '未在录音中检测到清晰人声',
        );
      } else {
        await repository.saveTranscript(recordingId, utterances);
      }
    } catch (e) {
      await repository.setStatus(
        recordingId,
        RecordingStatus.error,
        errorMessage: e.toString(),
      );
      rethrow;
    } finally {
      _transcriptionProgress.remove(recordingId);
      await refreshRecordings();
    }
  }

  Future<LlmSummaryResult> summarizeRecording(
    String recordingId,
    SummaryTemplate template,
  ) async {
    final rec = findRecording(recordingId) ?? await repository.getById(recordingId);
    if (rec == null) throw StateError('未找到该录音');

    _summarizingIds.add(recordingId);
    notifyListeners();
    try {
      final result = await _llmService.generateSummary(
        recording: rec,
        template: template,
        settings: _settings,
      );
      await repository.saveSummary(
        recordingId,
        summary: result.content,
        templateName: template.label,
      );
      await refreshRecordings();
      return result;
    } finally {
      _summarizingIds.remove(recordingId);
      notifyListeners();
    }
  }

  Future<void> exportRecording(Recording rec, ExportFormat format) =>
      _exportService.shareExport(rec, format);

  @override
  void dispose() {
    recorder.removeListener(_onRecorderChanged);
    recorder.dispose();
    super.dispose();
  }
}
