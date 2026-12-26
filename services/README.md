<h1 align="center">fiber_services_network_media</h1>

<p align="center">
  <strong>A store that lists, counts and deletes the media the app keeps from the network, kind by kind, for a storage screen or a cleanup job of the services.</strong>
</p>

<p align="center">
  <a href="https://pub.dev/packages/fiber_services_network_media"><img src="https://img.shields.io/pub/v/fiber_services_network_media.svg" alt="pub version"></a>
  <a href="https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml"><img src="https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://pub.dev/packages/fiber_services_network_media/score"><img src="https://img.shields.io/pub/points/fiber_services_network_media" alt="pub points"></a>
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-proprietary-lightgrey.svg" alt="License"></a>
</p>

<p align="center">
  <a href="https://pub.dev/documentation/fiber_services_network_media/latest/">API reference</a> |
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/services/example/lib/main.dart">Example</a> |
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/services/CHANGELOG.md">Changelog</a> |
  <a href="https://github.com/d-fiber/fiber_network_media">All the fiber_network_media packages</a>
</p>

It reads the same table and the same folders as the app, so what it deletes is gone for the app too, and it draws nothing.

## Installation

```sh
flutter pub add fiber_services_network_media
```

## Quick start

```dart
import 'package:fiber_services_network_media/fiber_services_network_media.dart';

Future<void> main() async {
  final store = NetworkMediaStore();
  await store.initialize();
  try {
    for (final usage in store.usage()) {
      print('${usage.kind.name}: ${usage.count} files, ${usage.bytes} bytes');
    }
    await store.kind(MediaKind.image).delete();
    await store.olderThan(age: const Duration(days: 30)).delete();
  } finally {
    await store.dispose();
  }
}
```

See [`example/lib/main.dart`](https://github.com/d-fiber/fiber_network_media/blob/main/services/example/lib/main.dart) for a storage screen that counts and clears the media of each kind.


## License

Copyright (C) 2026 Fiber. All rights reserved. The terms are in [LICENSE](https://github.com/d-fiber/fiber_network_media/blob/main/LICENSE).
