/// Chunked, resumable upload engine. Bring your own transport.
library;

import 'dart:async';
import 'dart:math' as math;

class ChunkRange {
  const ChunkRange(this.index, this.start, this.end);
  final int index;
  final int start;
  final int end; // end exclusive
  int get length => end - start;
  @override
  bool operator ==(Object other) =>
      other is ChunkRange &&
      index == other.index &&
      start == other.start &&
      end == other.end;
  @override
  int get hashCode => Object.hash(index, start, end);
}

List<ChunkRange> planChunks(int totalBytes, int chunkSize) {
  if (totalBytes < 0) throw ArgumentError.value(totalBytes, 'totalBytes');
  if (chunkSize <= 0) throw ArgumentError.value(chunkSize, 'chunkSize');
  return [
    for (var s = 0, i = 0; s < totalBytes; s += chunkSize, i++)
      ChunkRange(i, s, math.min(s + chunkSize, totalBytes)),
  ];
}

/// Uploads one chunk; return the server-acknowledged byte count.
abstract interface class UploadTransport {
  Future<void> uploadChunk(String uploadId, ChunkRange chunk, List<int> bytes);
  Future<void> complete(String uploadId);
}

enum UploadStatus { idle, uploading, paused, completed, failed, cancelled }

class UploadProgress {
  const UploadProgress(this.uploadedBytes, this.totalBytes, this.status);
  final int uploadedBytes;
  final int totalBytes;
  final UploadStatus status;
  double get fraction => totalBytes == 0 ? 1 : uploadedBytes / totalBytes;
}

/// Resumable uploader: completed chunks are remembered (and can be
/// persisted via [exportState]/[importState]) so a dropped connection
/// never restarts a large upload from zero.
class ResumableUploader {
  ResumableUploader({
    required this.transport,
    required this.uploadId,
    required this.readBytes,
    this.chunkSize = 256 * 1024,
    this.maxRetries = 3,
  });
  final UploadTransport transport;
  final String uploadId;
  final Future<List<int>> Function(ChunkRange chunk) readBytes;
  final int chunkSize;
  final int maxRetries;
  final Set<int> _done = {};
  UploadStatus _status = UploadStatus.idle;
  final _controller = StreamController<UploadProgress>.broadcast();
  Stream<UploadProgress> get progress => _controller.stream;
  UploadStatus get status => _status;

  Map<String, Object?> exportState() => {
        'uploadId': uploadId,
        'done': _done.toList()..sort(),
      };
  void importState(Map<String, Object?> state) {
    _done
      ..clear()
      ..addAll((state['done'] as List? ?? []).cast<int>());
  }

  void pause() {
    if (_status == UploadStatus.uploading) _status = UploadStatus.paused;
  }

  void cancel() => _status = UploadStatus.cancelled;

  Future<void> start(int totalBytes) async {
    _status = UploadStatus.uploading;
    final chunks = planChunks(totalBytes, chunkSize);
    var uploaded = chunks
        .where((c) => _done.contains(c.index))
        .fold(0, (a, c) => a + c.length);
    void emit() =>
        _controller.add(UploadProgress(uploaded, totalBytes, _status));
    emit();
    for (final chunk in chunks) {
      if (_done.contains(chunk.index)) continue;
      if (_status != UploadStatus.uploading) {
        emit();
        return;
      }
      var attempt = 0;
      while (true) {
        try {
          await transport.uploadChunk(uploadId, chunk, await readBytes(chunk));
          break;
        } catch (_) {
          if (++attempt > maxRetries) {
            _status = UploadStatus.failed;
            emit();
            rethrow;
          }
          await Future<void>.delayed(
            Duration(milliseconds: 200 * (1 << attempt)),
          );
        }
      }
      _done.add(chunk.index);
      uploaded += chunk.length;
      emit();
    }
    await transport.complete(uploadId);
    _status = UploadStatus.completed;
    emit();
  }

  Future<void> dispose() => _controller.close();
}
