import 'dart:convert';

enum RecordingFormat {
  wav16k('wav', 'WAV 16kHz（豆包/OpenAI通用直传）'),
  m4a('m4a', 'M4A 压缩（超长省空间）');

  const RecordingFormat(this.extension, this.label);
  final String extension;
  final String label;

  static RecordingFormat fromCode(String? code) {
    return RecordingFormat.values.firstWhere(
      (e) => e.extension == code,
      orElse: () => RecordingFormat.wav16k,
    );
  }
}

enum RecordingStatus {
  recording,
  completed,
  transcribing,
  transcribed,
  error;

  static RecordingStatus fromName(String? value) {
    return RecordingStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => RecordingStatus.completed,
    );
  }
}

class AudioSegment {
  const AudioSegment({
    required this.id,
    required this.recordingId,
    required this.index,
    required this.filePath,
    required this.durationMs,
    required this.fileSizeBytes,
    required this.createdAt,
  });

  final String id;
  final String recordingId;
  final int index;
  final String filePath;
  final int durationMs;
  final int fileSizeBytes;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
    'id': id,
    'recording_id': recordingId,
    'seg_index': index,
    'file_path': filePath,
    'duration_ms': durationMs,
    'file_size_bytes': fileSizeBytes,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory AudioSegment.fromMap(Map<String, Object?> map) => AudioSegment(
    id: map['id'] as String,
    recordingId: map['recording_id'] as String,
    index: (map['seg_index'] as num).toInt(),
    filePath: map['file_path'] as String,
    durationMs: (map['duration_ms'] as num).toInt(),
    fileSizeBytes: (map['file_size_bytes'] as num).toInt(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as num).toInt(),
    ),
  );
}

class Bookmark {
  const Bookmark({
    required this.id,
    required this.recordingId,
    required this.offsetMs,
    required this.label,
    required this.createdAt,
  });

  final String id;
  final String recordingId;
  final int offsetMs;
  final String label;
  final DateTime createdAt;

  Bookmark copyWith({String? label, int? offsetMs}) => Bookmark(
    id: id,
    recordingId: recordingId,
    offsetMs: offsetMs ?? this.offsetMs,
    label: label ?? this.label,
    createdAt: createdAt,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'recording_id': recordingId,
    'offset_ms': offsetMs,
    'label': label,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory Bookmark.fromMap(Map<String, Object?> map) => Bookmark(
    id: map['id'] as String,
    recordingId: map['recording_id'] as String,
    offsetMs: (map['offset_ms'] as num).toInt(),
    label: (map['label'] as String?) ?? '',
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (map['created_at'] as num).toInt(),
    ),
  );
}

class TranscriptUtterance {
  const TranscriptUtterance({
    required this.id,
    required this.recordingId,
    required this.index,
    required this.startMs,
    required this.endMs,
    required this.text,
    this.speakerId,
  });

  final String id;
  final String recordingId;
  final int index;
  final int startMs;
  final int endMs;
  final String text;
  final String? speakerId;

  Map<String, Object?> toMap() => {
    'id': id,
    'recording_id': recordingId,
    'utt_index': index,
    'start_ms': startMs,
    'end_ms': endMs,
    'speaker_id': speakerId,
    'text': text,
  };

  factory TranscriptUtterance.fromMap(Map<String, Object?> map) =>
      TranscriptUtterance(
        id: map['id'] as String,
        recordingId: map['recording_id'] as String,
        index: (map['utt_index'] as num).toInt(),
        startMs: (map['start_ms'] as num).toInt(),
        endMs: (map['end_ms'] as num).toInt(),
        speakerId: map['speaker_id'] as String?,
        text: (map['text'] as String?) ?? '',
      );
}

class Recording {
  const Recording({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.durationMs,
    required this.format,
    required this.status,
    required this.segmentCount,
    this.summary,
    this.summaryTemplate,
    this.errorMessage,
    this.speakerNames = const {},
    this.segments = const [],
    this.bookmarks = const [],
    this.utterances = const [],
    this.isSynced = false,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int durationMs;
  final RecordingFormat format;
  final RecordingStatus status;
  final int segmentCount;
  final String? summary;
  final String? summaryTemplate;
  final String? errorMessage;
  final Map<String, String> speakerNames;
  final List<AudioSegment> segments;
  final List<Bookmark> bookmarks;
  final List<TranscriptUtterance> utterances;
  final bool isSynced;

  bool get hasTranscript => utterances.isNotEmpty;
  bool get hasBookmarks => bookmarks.isNotEmpty;
  bool get hasSummary => summary != null && summary!.trim().isNotEmpty;

  int get speakerCount {
    final ids = utterances
        .map((u) => u.speakerId)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toSet();
    return ids.length;
  }

  String displaySpeakerName(String? speakerId) {
    if (speakerId == null || speakerId.isEmpty) return '说话人';
    final custom = speakerNames[speakerId];
    if (custom != null && custom.trim().isNotEmpty) return custom.trim();
    if (speakerId.startsWith('S')) {
      return '说话人 ${speakerId.substring(1)}';
    }
    return '说话人 $speakerId';
  }

  String? get previewSnippet {
    if (hasSummary) {
      final firstLine = summary!
          .split('\n')
          .map((l) => l.replaceAll(RegExp(r'^[\-\*\•\#\s]+'), '').trim())
          .firstWhere((l) => l.isNotEmpty, orElse: () => '');
      if (firstLine.isNotEmpty) return firstLine;
    }
    if (utterances.isNotEmpty) {
      return utterances.take(2).map((u) => u.text).join(' ');
    }
    return null;
  }

  Recording copyWith({
    String? title,
    DateTime? updatedAt,
    int? durationMs,
    RecordingFormat? format,
    RecordingStatus? status,
    int? segmentCount,
    String? summary,
    bool clearSummary = false,
    String? summaryTemplate,
    String? errorMessage,
    bool clearError = false,
    Map<String, String>? speakerNames,
    List<AudioSegment>? segments,
    List<Bookmark>? bookmarks,
    List<TranscriptUtterance>? utterances,
    bool? isSynced,
  }) => Recording(
    id: id,
    title: title ?? this.title,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    durationMs: durationMs ?? this.durationMs,
    format: format ?? this.format,
    status: status ?? this.status,
    segmentCount: segmentCount ?? this.segmentCount,
    summary: clearSummary ? null : (summary ?? this.summary),
    summaryTemplate: summaryTemplate ?? this.summaryTemplate,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    speakerNames: speakerNames ?? this.speakerNames,
    segments: segments ?? this.segments,
    bookmarks: bookmarks ?? this.bookmarks,
    utterances: utterances ?? this.utterances,
    isSynced: isSynced ?? this.isSynced,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
    'duration_ms': durationMs,
    'format': format.extension,
    'status': status.name,
    'segment_count': segmentCount,
    'summary': summary,
    'summary_template': summaryTemplate,
    'error_message': errorMessage,
    'speaker_names_json': jsonEncode(speakerNames),
    'is_synced': isSynced ? 1 : 0,
  };

  factory Recording.fromMap(
    Map<String, Object?> map, {
    List<AudioSegment> segments = const [],
    List<Bookmark> bookmarks = const [],
    List<TranscriptUtterance> utterances = const [],
  }) {
    Map<String, String> parsedSpeakers = {};
    final rawSpeakers = map['speaker_names_json'] as String?;
    if (rawSpeakers != null && rawSpeakers.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawSpeakers) as Map<String, dynamic>;
        parsedSpeakers = decoded.map((k, v) => MapEntry(k, v.toString()));
      } catch (_) {}
    }

    return Recording(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? '未命名录音',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as num).toInt(),
      ),
      durationMs: (map['duration_ms'] as num).toInt(),
      format: RecordingFormat.fromCode(map['format'] as String?),
      status: RecordingStatus.fromName(map['status'] as String?),
      segmentCount: (map['segment_count'] as num).toInt(),
      summary: map['summary'] as String?,
      summaryTemplate: map['summary_template'] as String?,
      errorMessage: map['error_message'] as String?,
      speakerNames: parsedSpeakers,
      segments: segments,
      bookmarks: bookmarks,
      utterances: utterances,
      isSynced: ((map['is_synced'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}
