import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../domain/models/recording.dart';

/// Unified multi-segment audio player.
/// Maps global recording timestamps across segmented files transparently so
/// long recordings scrub and seek seamlessly as one single track.
class SegmentPlayerService extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();

  List<AudioSegment> _segments = const [];
  List<int> _segmentStartOffsetsMs = const [];
  final ValueNotifier<int> positionMsNotifier = ValueNotifier<int>(0);
  int _totalDurationMs = 0;
  int _positionMs = 0;
  bool _isPlaying = false;
  bool _isLoading = false;
  double _speed = 1.0;
  String? _loadedRecordingId;
  String? _error;

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<int?>? _indexSub;

  static const List<double> speedOptions = [0.75, 1.0, 1.25, 1.5, 2.0];

  int get positionMs => _positionMs;
  int get totalDurationMs => _totalDurationMs;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  double get speed => _speed;
  String? get error => _error;

  SegmentPlayerService() {
    _posSub = _player.positionStream.listen((localPos) {
      final idx = _player.currentIndex ?? 0;
      if (idx >= 0 && idx < _segmentStartOffsetsMs.length) {
        final nextGlobal = _segmentStartOffsetsMs[idx] + localPos.inMilliseconds;
        _positionMs = nextGlobal.clamp(0, _totalDurationMs > 0 ? _totalDurationMs : nextGlobal);
        positionMsNotifier.value = _positionMs;
      }
    });

    _stateSub = _player.playerStateStream.listen((state) {
      final completed = state.processingState == ProcessingState.completed;
      _isPlaying = state.playing && !completed;
      if (completed) {
        _player.pause();
        _positionMs = _totalDurationMs;
        positionMsNotifier.value = _positionMs;
      }
      notifyListeners();
    });

    _indexSub = _player.currentIndexStream.listen((_) {
      notifyListeners();
    });
  }

  Future<void> loadRecording(Recording recording) async {
    if (_loadedRecordingId == recording.id && _segments.length == recording.segments.length) {
      return;
    }
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final validSegments = recording.segments
          .where((s) => File(s.filePath).existsSync())
          .toList();

      _segments = validSegments;
      _loadedRecordingId = recording.id;

      final offsets = <int>[];
      var acc = 0;
      for (final seg in validSegments) {
        offsets.add(acc);
        acc += seg.durationMs;
      }
      _segmentStartOffsetsMs = offsets;
      _totalDurationMs = acc > 0 ? acc : recording.durationMs;
      _positionMs = 0;

      if (validSegments.isEmpty) {
        _error = '本地音频文件不存在';
        return;
      }

      final sources = validSegments
          .map((s) => AudioSource.file(s.filePath))
          .toList();
      await _player.setAudioSources(sources, preload: true);
      await _player.setSpeed(_speed);

      // Refine total duration if single segment reports more exact metadata
      if (validSegments.length == 1 && _player.duration != null) {
        final realMs = _player.duration!.inMilliseconds;
        if (realMs > 0) _totalDurationMs = realMs;
      }
    } catch (e) {
      _error = '音频加载失败：$e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> togglePlayPause() async {
    if (_segments.isEmpty) return;
    if (_isPlaying) {
      await _player.pause();
    } else {
      if (_totalDurationMs > 0 && _positionMs >= _totalDurationMs - 200) {
        await seekToMs(0);
      }
      await _player.play();
    }
  }

  Future<void> play() async {
    if (_segments.isEmpty) return;
    if (!_isPlaying) {
      await _player.play();
    }
  }

  Future<void> pause() async {
    if (_isPlaying) {
      await _player.pause();
    }
  }

  Future<void> seekToMs(int globalMs, {bool autoPlay = false}) async {
    if (_segments.isEmpty) return;
    final targetMs = globalMs.clamp(0, _totalDurationMs);

    var targetIndex = 0;
    for (var i = 0; i < _segmentStartOffsetsMs.length; i++) {
      if (_segmentStartOffsetsMs[i] <= targetMs) {
        targetIndex = i;
      } else {
        break;
      }
    }
    final localMs = (targetMs - _segmentStartOffsetsMs[targetIndex]).clamp(
      0,
      _segments[targetIndex].durationMs,
    );

    _positionMs = targetMs;
    positionMsNotifier.value = targetMs;

    await _player.seek(
      Duration(milliseconds: localMs),
      index: targetIndex,
    );
    if (autoPlay && !_isPlaying) {
      await _player.play();
    }
  }

  Future<void> skipBySeconds(int deltaSeconds) async {
    await seekToMs(_positionMs + deltaSeconds * 1000);
  }

  Future<void> cycleSpeed() async {
    final curIdx = speedOptions.indexOf(_speed);
    final next = speedOptions[(curIdx + 1) % speedOptions.length];
    await setSpeed(next);
  }

  Future<void> setSpeed(double nextSpeed) async {
    _speed = nextSpeed;
    await _player.setSpeed(nextSpeed);
    notifyListeners();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _stateSub?.cancel();
    _indexSub?.cancel();
    positionMsNotifier.dispose();
    _player.dispose();
    super.dispose();
  }
}
