# resumable_upload_kit

Chunked resumable uploads for Dart and Flutter with pause, resume, retry, progress, and serializable state over any transport.

## Install

```yaml
dependencies:
  resumable_upload_kit: ^0.1.0
```

## Usage

```dart
final uploader = ResumableUploader(transport: myTransport, uploadId: 'file-1', readBytes: (c) => file.readRange(c.start, c.end));
await uploader.start(fileSize);
```

## License

MIT © Romaan Ahmad Khan
