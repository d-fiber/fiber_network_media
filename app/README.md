# fiber_app_network_media

[![pub package](https://img.shields.io/pub/v/fiber_app_network_media.svg)](https://pub.dev/packages/fiber_app_network_media)
[![CI](https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml/badge.svg)](https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml)

Images of URLs for a Flutter app, downloaded once, kept on the device for a time you choose and under a budget, and drawn with their blurhash by `NetworkImageView`.

The package keeps images only, and its files are not encrypted, so keep the images only the user may see in a store of your own. Listing and clearing what is kept belongs to the services, with [fiber_services_network_media](https://pub.dev/packages/fiber_services_network_media).

## Installation

```sh
flutter pub add fiber_app_network_media
```

## Usage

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

See [`example/lib/main.dart`](https://github.com/d-fiber/fiber_network_media/blob/main/app/example/lib/main.dart) for an app with a time to live per image and a download the user starts, pauses and resumes.

The changes are in [CHANGELOG.md](https://github.com/d-fiber/fiber_network_media/blob/main/app/CHANGELOG.md).
