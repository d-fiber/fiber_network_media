<h1 align="center">fiber_network_media</h1>

<p align="center">
  <strong>Network media for Flutter apps, downloaded once and kept on the device under a budget.</strong>
</p>

<p align="center">
  <a href="https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml"><img src="https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-proprietary-lightgrey.svg" alt="License"></a>
</p>

<p align="center">
  <a href="https://github.com/d-fiber/fiber_network_media/tree/main/app">App side</a> |
  <a href="https://github.com/d-fiber/fiber_network_media/tree/main/services">Services side</a> |
  <a href="https://github.com/d-fiber/fiber_network_media/tree/main/foundation">Foundation</a>
</p>

Images drawn with their blurhash while they load, and files streamed to the disk and tracked in an encrypted table. The app downloads and draws, the services list, count and delete, and both read the same storage.

## Features

- **Downloaded once.** An image is fetched the first time it is shown, then read from the device for the time to live you choose.
- **A budget, kept.** What is kept stays under a budget, and the media used least recently go first.
- **Blurhash while loading.** `NetworkImageView` draws the blurhash of an image until it arrives, then fades it in.
- **Any kind of media.** One table of entries for images, videos, sounds and documents, so a package can keep offline videos next to the images.
- **A storage screen.** The services count the files and the bytes of each kind and clear them, and what they delete is gone for the app too.

## Packages

| Package | pub.dev | What it does |
| --- | --- | --- |
| [`fiber_app_network_media`](https://github.com/d-fiber/fiber_network_media/tree/main/app) | [![pub package](https://img.shields.io/pub/v/fiber_app_network_media.svg)](https://pub.dev/packages/fiber_app_network_media) | The app side: images downloaded once, cached and drawn with their blurhash. |
| [`fiber_services_network_media`](https://github.com/d-fiber/fiber_network_media/tree/main/services) | [![pub package](https://img.shields.io/pub/v/fiber_services_network_media.svg)](https://pub.dev/packages/fiber_services_network_media) | The services side: what is stored, the room it takes and the deletions. |
| [`fiber_network_media`](https://github.com/d-fiber/fiber_network_media/tree/main/foundation) | [![pub package](https://img.shields.io/pub/v/fiber_network_media.svg)](https://pub.dev/packages/fiber_network_media) | The storage both sides share: the table of entries, the files and the eviction. |

## Installation

An app takes the two sides, which bring the foundation:

```sh
flutter pub add fiber_app_network_media fiber_services_network_media
```

## Quick start

```dart
import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  NetworkImageCache.initialize();
  runApp(
    MaterialApp(
      home: NetworkImageView(url: Uri.parse('https://example.com/owl.jpg'), height: 200),
    ),
  );
}
```

The files of the app side are not encrypted, so keep the images only the user may see in a store of your own.

## Documentation

- [fiber_app_network_media](https://github.com/d-fiber/fiber_network_media/tree/main/app) and its [example](https://github.com/d-fiber/fiber_network_media/blob/main/app/example/lib/main.dart): a time to live per image and a download the user starts, pauses and resumes.
- [fiber_services_network_media](https://github.com/d-fiber/fiber_network_media/tree/main/services) and its [example](https://github.com/d-fiber/fiber_network_media/blob/main/services/example/lib/main.dart): a storage screen that counts and clears the media of each kind.
- [fiber_network_media](https://github.com/d-fiber/fiber_network_media/tree/main/foundation) and its [example](https://github.com/d-fiber/fiber_network_media/blob/main/foundation/example/lib/main.dart): videos saved to watch offline under a budget.
- The API reference of each package on pub.dev: [app](https://pub.dev/documentation/fiber_app_network_media/latest/), [services](https://pub.dev/documentation/fiber_services_network_media/latest/), [foundation](https://pub.dev/documentation/fiber_network_media/latest/).

## Testing

Each package runs its tests from its own folder:

```sh
cd app && flutter test
```

The tests that measure time, frames or memory are tagged `performance` and skipped by default, because a busy machine changes what they measure. Run them on a quiet machine:

```sh
cd app && flutter test --run-skipped --tags performance
```

## License

Copyright (C) 2026 Fiber. All rights reserved. The terms are in [LICENSE](https://github.com/d-fiber/fiber_network_media/blob/main/LICENSE).
