# resumable_upload_kit

[![pub package](https://img.shields.io/pub/v/resumable_upload_kit.svg)](https://pub.dev/packages/resumable_upload_kit) [![pub points](https://img.shields.io/pub/points/resumable_upload_kit)](https://pub.dev/packages/resumable_upload_kit/score) [![likes](https://img.shields.io/pub/likes/resumable_upload_kit)](https://pub.dev/packages/resumable_upload_kit)

**Chunked uploads that resume instead of restarting from zero.**

## Why

A 200 MB video upload drops at 92% on hotel Wi-Fi and your app starts again from byte zero. Users blame your app, not the network. Most upload code is welded to one backend SDK, so you cannot reuse it.

## Features

- Chunked upload over **any** transport — you implement two methods
- Completed chunks are remembered; resume skips them
- Serializable state (`exportState` / `importState`) — survive app restarts
- Pause / cancel between chunks
- Per-chunk retry with exponential backoff (200ms → 400ms → 800ms…)
- Broadcast progress stream with byte counts and status
- Pure Dart — works in Flutter, CLI and server code

## Installation

```yaml
dependencies:
  resumable_upload_kit: ^0.1.1
```

```bash
flutter pub add resumable_upload_kit
```

## Usage

```dart
import 'package:resumable_upload_kit/resumable_upload_kit.dart';

class MyTransport implements UploadTransport {
  @override
  Future<void> uploadChunk(String uploadId, ChunkRange chunk, List<int> bytes) =>
      api.putChunk(uploadId, chunk.index, bytes); // your backend

  @override
  Future<void> complete(String uploadId) => api.complete(uploadId);
}

final uploader = ResumableUploader(
  transport: MyTransport(),
  uploadId: 'video-42',
  chunkSize: 512 * 1024,
  maxRetries: 3,
  readBytes: (c) => file.readRange(c.start, c.end), // your file reader
);

uploader.progress.listen((p) =>
    print('\${(p.fraction * 100).toStringAsFixed(0)}% \${p.status}'));

await uploader.start(fileSize);
// uploader.pause();  uploader.cancel();
// Persist uploader.exportState() and importState() it on next launch.
```

## API

| API | Description |
| --- | --- |
| `ResumableUploader` | `transport`, `uploadId`, `readBytes`, `chunkSize` (256 KiB), `maxRetries` (3); `start(totalBytes)`, `pause()`, `cancel()` |
| `UploadTransport` | Interface: `uploadChunk(id, chunk, bytes)`, `complete(id)` |
| `planChunks(total, size)` | Deterministic `List<ChunkRange>` covering the file |
| `UploadProgress` | `uploadedBytes`, `totalBytes`, `status`, `fraction` |
| `exportState / importState` | JSON-safe map of completed chunk indexes |

## How it works

The file is split into deterministic `ChunkRange`s. Each chunk is uploaded with bounded retries; successes are recorded in a done-set that can be exported as JSON and restored later, so a resumed upload only sends missing chunks. Status is checked between chunks, making pause/cancel responsive without cancelling an in-flight request.

## Example

See [`example/example.dart`](example/example.dart) for a runnable minimal example.

## Contributing

Issues and pull requests are welcome on [GitHub](https://github.com/romaan-khan/resumable_upload_kit).

## License

MIT © Romaan Ahmad Khan
