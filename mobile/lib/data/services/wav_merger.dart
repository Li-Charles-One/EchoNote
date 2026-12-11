import 'dart:io';
import 'dart:typed_data';

/// Pure-Dart PCM WAV header & streaming concatenator.
/// Allows zero-ffmpeg merging of 16kHz mono PCM WAV segments on device.
class WavMerger {
  /// Parses data chunk offset and length inside a standard RIFF WAV file.
  static ({int dataOffset, int dataSize, Uint8List headerPrefix})? _inspectWav(
    RandomAccessFile raf,
    int fileLength,
  ) {
    if (fileLength < 44) return null;
    raf.setPositionSync(0);
    final probeLen = fileLength < 4096 ? fileLength : 4096;
    final bytes = raf.readSync(probeLen);
    if (bytes.length < 44) return null;

    final riff = String.fromCharCodes(bytes.sublist(0, 4));
    final wave = String.fromCharCodes(bytes.sublist(8, 12));
    if (riff != 'RIFF' || wave != 'WAVE') return null;

    var pos = 12;
    while (pos + 8 <= bytes.length) {
      final chunkId = String.fromCharCodes(bytes.sublist(pos, pos + 4));
      final chunkSize = ByteData.sublistView(
        bytes,
        pos + 4,
        pos + 8,
      ).getUint32(0, Endian.little);
      if (chunkId == 'data') {
        final dataOffset = pos + 8;
        final actualRemaining = fileLength - dataOffset;
        final safeSize = chunkSize > 0 && chunkSize <= actualRemaining
            ? chunkSize
            : actualRemaining;
        return (
          dataOffset: dataOffset,
          dataSize: safeSize,
          headerPrefix: bytes.sublist(0, dataOffset),
        );
      }
      pos += 8 + chunkSize + (chunkSize.isOdd ? 1 : 0);
    }
    return null;
  }

  /// Estimates PCM WAV duration in milliseconds from header & file length.
  static int? estimateWavDurationMs(String filePath) {
    final file = File(filePath);
    if (!file.existsSync()) return null;
    final len = file.lengthSync();
    if (len < 44) return null;
    final raf = file.openSync();
    try {
      final info = _inspectWav(raf, len);
      if (info == null) return null;
      final header = info.headerPrefix;
      if (header.length < 36) return null;
      // Locate 'fmt ' chunk to read byteRate (offset +8 inside fmt chunk)
      var pos = 12;
      while (pos + 8 <= header.length) {
        final id = String.fromCharCodes(header.sublist(pos, pos + 4));
        final size = ByteData.sublistView(
          header,
          pos + 4,
          pos + 8,
        ).getUint32(0, Endian.little);
        if (id == 'fmt ' && pos + 8 + 12 <= header.length) {
          final byteRate = ByteData.sublistView(
            header,
            pos + 8 + 8,
            pos + 8 + 12,
          ).getUint32(0, Endian.little);
          if (byteRate > 0) {
            return ((info.dataSize / byteRate) * 1000).round();
          }
          break;
        }
        pos += 8 + size + (size.isOdd ? 1 : 0);
      }
      return null;
    } finally {
      raf.closeSync();
    }
  }

  /// Streams multiple compatible PCM WAV files into [outputPath].
  /// Returns the output [File] if at least one valid WAV segment was merged.
  static Future<File> mergeWavFiles(
    List<String> inputPaths,
    String outputPath,
  ) async {
    final validFiles = <({File file, int dataOffset, int dataSize, Uint8List header})>[];

    for (final p in inputPaths) {
      final f = File(p);
      if (!f.existsSync()) continue;
      final len = f.lengthSync();
      final raf = f.openSync();
      try {
        final info = _inspectWav(raf, len);
        if (info != null && info.dataSize > 0) {
          validFiles.add((
            file: f,
            dataOffset: info.dataOffset,
            dataSize: info.dataSize,
            header: info.headerPrefix,
          ));
        }
      } finally {
        raf.closeSync();
      }
    }

    if (validFiles.isEmpty) {
      throw StateError('没有可合并的有效 WAV 音频分片');
    }

    if (validFiles.length == 1) {
      return validFiles.first.file.copy(outputPath);
    }

    final baseHeader = Uint8List.fromList(validFiles.first.header);
    var totalDataSize = 0;
    for (final item in validFiles) {
      totalDataSize += item.dataSize;
    }

    // Update RIFF chunk size (bytes 4..8) and 'data' chunk size (last 4 bytes of header)
    final headerData = ByteData.sublistView(baseHeader);
    headerData.setUint32(
      4,
      baseHeader.length - 8 + totalDataSize,
      Endian.little,
    );
    headerData.setUint32(
      baseHeader.length - 4,
      totalDataSize,
      Endian.little,
    );

    final outFile = File(outputPath);
    final sink = outFile.openWrite();
    try {
      sink.add(baseHeader);
      const chunkSize = 256 * 1024;
      for (final item in validFiles) {
        final raf = await item.file.open();
        try {
          await raf.setPosition(item.dataOffset);
          var remaining = item.dataSize;
          while (remaining > 0) {
            final toRead = remaining < chunkSize ? remaining : chunkSize;
            final buf = await raf.read(toRead);
            if (buf.isEmpty) break;
            sink.add(buf);
            remaining -= buf.length;
          }
        } finally {
          await raf.close();
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    return outFile;
  }
}
