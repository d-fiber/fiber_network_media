<h1 align="center">fiber_network_media</h1>

<p align="center">
  <strong>The storage shared by every package that keeps media fetched from the network: one encrypted table of entries for images, videos, sounds and documents, the files streamed to the disk, and the eviction under a budget.</strong>
</p>

<p align="center">
  <a href="https://pub.dev/packages/fiber_network_media"><img src="https://img.shields.io/pub/v/fiber_network_media.svg" alt="pub version"></a>
  <a href="https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml"><img src="https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://pub.dev/packages/fiber_network_media/score"><img src="https://img.shields.io/pub/points/fiber_network_media" alt="pub points"></a>
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-proprietary-lightgrey.svg" alt="License"></a>
</p>

<p align="center">
  <a href="https://pub.dev/documentation/fiber_network_media/latest/">API reference</a> |
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/foundation/example/lib/main.dart">Example</a> |
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/foundation/CHANGELOG.md">Changelog</a> |
  <a href="https://github.com/d-fiber/fiber_network_media">All the fiber_network_media packages</a>
</p>

It holds no widget, no decoder and no HTTP client: your package downloads and draws, this one remembers what is on the device and deletes what is no longer kept. An app usually depends on [fiber_app_network_media](https://pub.dev/packages/fiber_app_network_media) and [fiber_services_network_media](https://pub.dev/packages/fiber_services_network_media), which bring it; depend on it to write a package that keeps media of its own, such as offline videos. `package:fiber_network_media/files.dart` uses `dart:io`, so it keeps no file in a browser.

## Installation

```sh
flutter pub add fiber_network_media
```

## Quick start

```dart
import 'package:fiber_network_media/files.dart';
import 'package:fiber_network_media/fiber_network_media.dart';

Future<String?> savedVideo(Uri url) async {
  final entries = MediaEntries();
  await entries.initialize();
  final files = MediaFiles.ofKind(MediaKind.video);
  await files.prepare();
  final entry = entries.url(url).get();
  return entry == null ? null : files.pathOf(entry.fileName);
}
```

Every read and write names its entries with a selector, then says what to do with them:

```dart
entries.key(key).get();                       // the entry of a key, or null
entries.kind(MediaKind.video).totalBytes();   // the bytes the videos take
entries.kind(MediaKind.video).oldestUsed(10); // the videos an eviction deletes first
entries.keys(keys).markUsed(DateTime.now().toUtc());
entries.all.save(fromServer);                 // several entries in one transaction
entries.kind(MediaKind.image).delete();       // the files stay: delete them through MediaFiles
await entries.dispose();
```

See [`example/lib/main.dart`](https://github.com/d-fiber/fiber_network_media/blob/main/foundation/example/lib/main.dart) for an app that saves videos to watch offline under a budget.


## License

Copyright (C) 2026 Fiber. All rights reserved. The terms are in [LICENSE](https://github.com/d-fiber/fiber_network_media/blob/main/LICENSE).
