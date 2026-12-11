import '../../../domain/models/app_settings.dart';
import '../../../domain/models/recording.dart';

typedef AsrProgressCallback = void Function(String message);

class AsrUtteranceDraft {
  const AsrUtteranceDraft({
    required this.startMs,
    required this.endMs,
    required this.text,
    this.speakerId,
  });

  final int startMs;
  final int endMs;
  final String text;
  final String? speakerId;
}

class AsrException implements Exception {
  const AsrException(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class AsrProvider {
  String get id;
  String get displayName;

  Future<List<AsrUtteranceDraft>> transcribe({
    required Recording recording,
    required AppSettings settings,
    AsrProgressCallback? onProgress,
  });
}
