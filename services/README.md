# fiber_services_network_media

[![pub package](https://img.shields.io/pub/v/fiber_services_network_media.svg)](https://pub.dev/packages/fiber_services_network_media)
[![CI](https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml/badge.svg)](https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml)

A store that lists, counts and deletes the media the app keeps from the network, kind by kind, for a storage screen or a cleanup job of the services.

It reads the same table and the same folders as the app, so what it deletes is gone for the app too, and it draws nothing.

## Installation

```sh
flutter pub add fiber_services_network_media
```

## Usage

```dart
import 'package:fiber_services_network_media/fiber_services_network_media.dart';

Future<void> main() async {
  final store = await NetworkMediaStore.open();
  try {
    for (final usage in store.usage()) {
      print('${usage.kind.name}: ${usage.count} files, ${usage.bytes} bytes');
    }
    await store.clear(kind: MediaKind.image);
  } finally {
    store.close();
  }
}
```

See [`example/lib/main.dart`](https://github.com/d-fiber/fiber_network_media/blob/main/services/example/lib/main.dart) for a storage screen that counts and clears the media of each kind.

The changes are in [CHANGELOG.md](https://github.com/d-fiber/fiber_network_media/blob/main/services/CHANGELOG.md).
