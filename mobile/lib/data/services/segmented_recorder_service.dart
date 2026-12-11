import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/recording.dart';
import '../repositories/recording_repository.dart';
import 'foreground_service.dart';
import 'wav_merger.dart';

enum RecorderSessionState {
  idle,
  recording,
  paused,
  interrupted,
}

class RecorderSnapshot {
  const RecorderSnapshot({
    required this.state,
    required this.elapsedMs,
    required this.segmentCount,
    required this.level,
    required this.levelDb,
    required this.bookmarks,
    this.recordingId,
    this.title = '',
    this.statusBanner,
    this.format = RecordingFormat.wav16k,
  });

  final RecorderSessionState state;
  final int elapsedMs;
  final int segmentCount;
  final double level; // 0.0 .. 1.0 normalized loudness
  final double levelDb; // raw dBFS (-60 .. 0)
  final List<Bookmark> bookmarks;
  final String? recordingId;
  final String title;
  final String? statusBanner;
  final RecordingFormat format;

  bool get isActive => state != RecorderSessionState.idle;
}

/// Crash-safe segmented long-duration audio recorder.
/// Automatically rolls finalized segment files every [segmentMinutes], persists
/// each segment immediately to SQLite, runs Android foreground service keep-alive,
/// and pauses cleanly on phone call / system audio interruptions.
class SegmentedRecorderService extends ChangeNotifier {
  SegmentedRecorderService({
    required RecordingRepository repository,
    required ForegroundRecordingService foregroundService,
  }) : _repository = repository,
       _foregroundService = foregroundService;

  final RecordingRepository _repository;
  final ForegroundRecordingService _foregroundService;
  final AudioRecorder _recorder = AudioRecorder();
  final Uuid _uuid = const Uuid();

  final ValueNotifier<double> levelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<double> dbNotifier = ValueNotifier<double>(-60.0);
  final ValueNotifier<int> elapsedMsNotifier = ValueNotifier<int>(0);

  RecorderSessionState _state = RecorderSessionState.idle;
  String? _recordingId;
  String _title = '';
  RecordingFormat _format = RecordingFormat.wav16k;
  int _segmentDurationLimitMs = 5 * 60 * 1000;

  int _completedSegmentsMs = 0;
  int _currentSegmentAccumulatedMs = 0;
  DateTime? _segmentResumedAt;
  int _currentSegmentIndex = 0;
  String? _currentSegmentPath;
  double _currentLevel = 0.0;
  double _currentDb = -60.0;
  String? _statusBanner;
  bool _isRolling = false;
  final List<Bookmark> _bookmarks = [];

  Timer? _tickTimer;
  Timer? _ampTimer;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;

  RecorderSnapshot get snapshot => RecorderSnapshot(
    state: _state,
    elapsedMs: _computeTotalElapsedMs(),
    segmentCount: _currentSegmentIndex + (_currentSegmentPath != null ? 1 : 0),
    level: _currentLevel,
    levelDb: _currentDb,
    bookmarks: List.unmodifiable(_bookmarks.reversed),
    recordingId: _recordingId,
    title: _title,
    statusBanner: _statusBanner,
    format: _format,
  );

  int _computeCurrentSegmentElapsedMs() {
    if (_state == RecorderSessionState.recording && _segmentResumedAt != null) {
      return _currentSegmentAccumulatedMs +
          DateTime.now().difference(_segmentResumedAt!).inMilliseconds;
    }
    return _currentSegmentAccumulatedMs;
  }

  int _computeTotalElapsedMs() =>
      _completedSegmentsMs + _computeCurrentSegmentElapsedMs();

  Future<bool> _ensurePermissions() async {
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) return false;
    if (Platform.isAndroid) {
      // Request POST_NOTIFICATIONS on Android 13+ so foreground notification is visible
      await Permission.notification.request();
    }
    return true;
  }

  Future<void> _configureAudioSession() async {
    // On Android, record_android manages AudioRecord & audio focus internally.
    // Requesting a second AudioSession focus on Android causes self-interruption
    // (onAudioFocusChange(-1)). Only configure AVAudioSession explicitly on iOS.
    if (!Platform.isIOS) return;

    final session = await AudioSession.instance;
    await session.configure(
      AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.allowBluetooth |
            AVAudioSessionCategoryOptions.defaultToSpeaker,
        avAudioSessionMode: AVAudioSessionMode.spokenAudio,
      ),
    );
    await session.setActive(true);

    await _interruptionSub?.cancel();
    _interruptionSub = session.interruptionEventStream.listen((event) async {
      if (event.begin && _state == RecorderSessionState.recording) {
        await _handleSystemInterruption();
      }
    });
  }

  RecordConfig _buildRecordConfig(RecordingFormat format) {
    return switch (format) {
      RecordingFormat.wav16k => const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
        autoGain: false,
        noiseSuppress: false,
      ),
      RecordingFormat.m4a => const RecordConfig(
        encoder: AudioEncoder.aacLc,
        sampleRate: 44100,
        bitRate: 64000,
        numChannels: 1,
        autoGain: false,
        noiseSuppress: false,
      ),
    };
  }

  Future<String> startNewRecording(AppSettings settings, {String? title}) async {
    if (_state != RecorderSessionState.idle) {
      return _recordingId!;
    }

    final permitted = await _ensurePermissions();
    if (!permitted) {
      throw StateError('未获得麦克风权限，请在系统设置中允许 EchoNote 使用麦克风');
    }

    await _configureAudioSession();

    final now = DateTime.now();
    final id = _uuid.v4();
    final defaultTitle =
        title?.trim().isNotEmpty == true
            ? title!.trim()
            : '录音 ${DateFormat('MM月dd日 HH:mm').format(now)}';

    _recordingId = id;
    _title = defaultTitle;
    _format = settings.recordingFormat;
    _segmentDurationLimitMs = settings.segmentMinutes.clamp(1, 30) * 60 * 1000;
    _completedSegmentsMs = 0;
    _currentSegmentAccumulatedMs = 0;
    _currentSegmentIndex = 0;
    _bookmarks.clear();
    _statusBanner = null;
    _currentLevel = 0.0;

    final recording = Recording(
      id: id,
      title: defaultTitle,
      createdAt: now,
      updatedAt: now,
      durationMs: 0,
      format: _format,
      status: RecordingStatus.recording,
      segmentCount: 1,
    );
    await _repository.create(recording);

    await _foregroundService.start(
      title: '正在录音 · $_title',
      content: '00:00:00 · 自动分段保护（第 1 段）',
    );

    await _startSegmentFile();
    _state = RecorderSessionState.recording;
    _startTimers();
    notifyListeners();
    return id;
  }

  Future<void> _startSegmentFile() async {
    final recId = _recordingId!;
    final dir = await _repository.recordingDirectory(recId);
    final idxStr = (_currentSegmentIndex + 1).toString().padLeft(4, '0');
    final filePath = p.join(dir.path, 'seg_$idxStr.${_format.extension}');
    _currentSegmentPath = filePath;
    _currentSegmentAccumulatedMs = 0;
    _segmentResumedAt = DateTime.now();

    await _recorder.start(_buildRecordConfig(_format), path: filePath);
  }

  Future<void> _finalizeCurrentSegmentFile() async {
    final recId = _recordingId;
    final expectedPath = _currentSegmentPath;
    if (recId == null || expectedPath == null) return;

    final elapsedSegMs = _computeCurrentSegmentElapsedMs();
    String? stoppedPath;
    try {
      stoppedPath = await _recorder.stop();
    } catch (_) {
      stoppedPath = expectedPath;
    }

    final actualPath = stoppedPath ?? expectedPath;
    final file = File(actualPath);
    if (file.existsSync()) {
      final size = file.lengthSync();
      if (size > 44) {
        final accurateMs = _format == RecordingFormat.wav16k
            ? (WavMerger.estimateWavDurationMs(actualPath) ?? elapsedSegMs)
            : elapsedSegMs;
        final safeMs = accurateMs > 0 ? accurateMs : elapsedSegMs;
        _completedSegmentsMs += safeMs;

        final segment = AudioSegment(
          id: _uuid.v4(),
          recordingId: recId,
          index: _currentSegmentIndex,
          filePath: actualPath,
          durationMs: safeMs,
          fileSizeBytes: size,
          createdAt: DateTime.now(),
        );
        await _repository.addSegment(
          segment,
          totalDurationMs: _completedSegmentsMs,
        );
        _currentSegmentIndex++;
      }
    }
    _currentSegmentPath = null;
    _currentSegmentAccumulatedMs = 0;
    _segmentResumedAt = null;
  }

  Future<void> _rolloverSegmentIfNeeded() async {
    if (_isRolling || _state != RecorderSessionState.recording) return;
    if (_computeCurrentSegmentElapsedMs() < _segmentDurationLimitMs) return;

    _isRolling = true;
    try {
      await _finalizeCurrentSegmentFile();
      if (_state == RecorderSessionState.recording) {
        await _startSegmentFile();
        notifyListeners();
      }
    } finally {
      _isRolling = false;
    }
  }

  Future<void> _handleSystemInterruption() async {
    if (_state != RecorderSessionState.recording) return;
    _statusBanner = '检测到系统通话或音频打断，已安全保存当前分片';
    await _finalizeCurrentSegmentFile();
    _state = RecorderSessionState.interrupted;
    _currentLevel = 0.0;
    await _foregroundService.update(
      title: '录音已安全暂停 · $_title',
      content: '已保存 $_currentSegmentIndex 段，通话结束后可点继续',
    );
    notifyListeners();
  }

  Future<void> pause() async {
    if (_state != RecorderSessionState.recording) return;
    if (_segmentResumedAt != null) {
      _currentSegmentAccumulatedMs +=
          DateTime.now().difference(_segmentResumedAt!).inMilliseconds;
      _segmentResumedAt = null;
    }
    try {
      await _recorder.pause();
    } catch (_) {
      // Fallback: finalize segment cleanly if platform pause isn't supported
      await _finalizeCurrentSegmentFile();
    }
    _state = RecorderSessionState.paused;
    _currentLevel = 0.0;
    await _foregroundService.update(
      title: '已暂停 · $_title',
      content: '${_formatClock(_computeTotalElapsedMs())} · 已安全保护',
    );
    notifyListeners();
  }

  Future<void> resume() async {
    if (_state != RecorderSessionState.paused &&
        _state != RecorderSessionState.interrupted) {
      return;
    }
    _statusBanner = null;
    if (Platform.isIOS) {
      final session = await AudioSession.instance;
      await session.setActive(true);
    }

    if (_currentSegmentPath == null) {
      await _startSegmentFile();
    } else {
      try {
        await _recorder.resume();
        _segmentResumedAt = DateTime.now();
      } catch (_) {
        await _startSegmentFile();
      }
    }
    _state = RecorderSessionState.recording;
    await _foregroundService.update(
      title: '正在录音 · $_title',
      content:
          '${_formatClock(_computeTotalElapsedMs())} · 自动分段保护（第 ${_currentSegmentIndex + 1} 段）',
    );
    notifyListeners();
  }

  Future<Bookmark?> addBookmark({String label = ''}) async {
    final recId = _recordingId;
    if (recId == null || _state == RecorderSessionState.idle) return null;
    final offsetMs = _computeTotalElapsedMs();
    final bm = Bookmark(
      id: _uuid.v4(),
      recordingId: recId,
      offsetMs: offsetMs,
      label: label.trim().isEmpty ? '重点时刻 #${_bookmarks.length + 1}' : label.trim(),
      createdAt: DateTime.now(),
    );
    _bookmarks.add(bm);
    await _repository.addBookmark(bm);
    notifyListeners();
    return bm;
  }

  Future<void> updateBookmarkLabel(String bookmarkId, String label) async {
    final idx = _bookmarks.indexWhere((b) => b.id == bookmarkId);
    if (idx != -1) {
      _bookmarks[idx] = _bookmarks[idx].copyWith(label: label.trim());
    }
    await _repository.updateBookmarkLabel(bookmarkId, label.trim());
    notifyListeners();
  }

  Future<void> updateTitle(String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty || _recordingId == null) return;
    _title = trimmed;
    await _repository.rename(_recordingId!, trimmed);
    notifyListeners();
  }

  Future<String?> stopAndSave() async {
    final recId = _recordingId;
    if (recId == null || _state == RecorderSessionState.idle) return null;

    _stopTimers();
    await _interruptionSub?.cancel();
    _interruptionSub = null;

    await _finalizeCurrentSegmentFile();
    await _foregroundService.stop();

    final savedCount = _currentSegmentIndex;
    final totalMs = _completedSegmentsMs;

    if (savedCount == 0) {
      await _repository.delete(recId);
      _resetState();
      notifyListeners();
      return null;
    }

    await _repository.finalizeRecording(
      recId,
      totalDurationMs: totalMs,
      segmentCount: savedCount,
      title: _title,
    );

    _resetState();
    notifyListeners();
    return recId;
  }

  void _resetState() {
    _state = RecorderSessionState.idle;
    _recordingId = null;
    _title = '';
    _completedSegmentsMs = 0;
    _currentSegmentAccumulatedMs = 0;
    _segmentResumedAt = null;
    _currentSegmentIndex = 0;
    _currentSegmentPath = null;
    _currentLevel = 0.0;
    _currentDb = -60.0;
    levelNotifier.value = 0.0;
    dbNotifier.value = -60.0;
    elapsedMsNotifier.value = 0;
    _statusBanner = null;
    _bookmarks.clear();
  }

  void _startTimers() {
    _stopTimers();
    var lastNotifSec = -1;
    _tickTimer = Timer.periodic(const Duration(milliseconds: 250), (_) async {
      if (_state == RecorderSessionState.recording) {
        final elapsed = _computeTotalElapsedMs();
        elapsedMsNotifier.value = elapsed;
        final sec = elapsed ~/ 1000;
        if (sec != lastNotifSec && sec % 5 == 0) {
          lastNotifSec = sec;
          _foregroundService.update(
            title: '正在录音 · $_title',
            content:
                '${_formatClock(elapsed)} · 第 ${_currentSegmentIndex + 1} 段保护中',
          );
        }
        await _rolloverSegmentIfNeeded();
      }
    });

    _ampTimer = Timer.periodic(const Duration(milliseconds: 80), (_) async {
      if (_state != RecorderSessionState.recording || _isRolling) {
        if (_currentLevel != 0.0) {
          _currentLevel = 0.0;
          _currentDb = -60.0;
          levelNotifier.value = 0.0;
          dbNotifier.value = -60.0;
        }
        return;
      }
      try {
        final amp = await _recorder.getAmplitude();
        _currentDb = amp.current.clamp(-60.0, 0.0);
        final normalized = ((_currentDb + 55.0) / 55.0).clamp(0.0, 1.0);
        _currentLevel = _currentLevel * 0.45 + normalized * 0.55;
        levelNotifier.value = _currentLevel;
        dbNotifier.value = _currentDb;
      } catch (_) {}
    });
  }

  void _stopTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _ampTimer?.cancel();
    _ampTimer = null;
  }

  static String _formatClock(int ms) {
    final totalSec = ms ~/ 1000;
    final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  void dispose() {
    _stopTimers();
    _interruptionSub?.cancel();
    levelNotifier.dispose();
    dbNotifier.dispose();
    elapsedMsNotifier.dispose();
    _recorder.dispose();
    super.dispose();
  }
}
