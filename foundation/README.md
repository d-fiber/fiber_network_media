# fiber_network_media

[![pub package](https://img.shields.io/pub/v/fiber_network_media.svg)](https://pub.dev/packages/fiber_network_media)
[![CI](https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml/badge.svg)](https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml)

The storage shared by every package that keeps media fetched from the network: one encrypted table of entries for images, videos, sounds and documents, the files streamed to the disk, and the eviction under a budget.

It holds no widget, no decoder and no HTTP client: your package downloads and draws, this one remembers what is on the device and deletes what is no longer kept. An app usually depends on [fiber_app_network_media](https://pub.dev/packages/fiber_app_network_media) and [fiber_services_network_media](https://pub.dev/packages/fiber_services_network_media), which bring it; depend on it to write a package that keeps media of its own, such as offline videos. `package:fiber_network_media/files.dart` uses `dart:io`, so it keeps no file in a browser.

## Installation

```sh
flutter pub add fiber_network_media
```

## Usage

```dart
import 'package:fiber_network_media/files.dart';
import 'package:fiber_network_media/fiber_network_media.dart';

Future<String?> savedVideo(Uri url) async {
  final entries = await MediaEntries.open();
  final files = MediaFiles.ofKind(MediaKind.video);
  await files.prepare();
  final entry = entries.findByUrl(url);
  return entry == null ? null : files.pathOf(entry.fileName);
}
```

See [`example/lib/main.dart`](https://github.com/d-fiber/fiber_network_media/blob/main/foundation/example/lib/main.dart) for an app that saves videos to watch offline under a budget.

The changes are in [CHANGELOG.md](https://github.com/d-fiber/fiber_network_media/blob/main/foundation/CHANGELOG.md).
