import 'package:resumable_upload_kit/resumable_upload_kit.dart';
import 'package:test/test.dart';

class Fake implements UploadTransport {
  final sent = <int>[];
  var failures = 0;
  @override
  Future<void> uploadChunk(String id, ChunkRange c, List<int> b) async {
    if (failures > 0) {
      failures--;
      throw Exception('drop');
    }
    sent.add(c.index);
  }

  @override
  Future<void> complete(String id) async {}
}

void main() {
  test('plans chunks', () {
    expect(planChunks(10, 4).map((c) => c.length), [4, 4, 2]);
    expect(planChunks(0, 4), isEmpty);
  });
  test('retries and resumes from exported state', () async {
    final fake = Fake()..failures = 1;
    final up = ResumableUploader(
      transport: fake,
      uploadId: 'u1',
      chunkSize: 4,
      readBytes: (c) async => List.filled(c.length, 0),
    );
    up.importState({
      'done': [0],
    });
    await up.start(10);
    expect(fake.sent, [1, 2]);
    expect(up.status, UploadStatus.completed);
  });
}
