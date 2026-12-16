<h1 align="center">fiber_app_network_media</h1>

<p align="center">
  <strong>Images of URLs for a Flutter app, downloaded once, kept on the device for a time you choose and under a budget, and drawn with their blurhash by `NetworkImageView`.</strong>
</p>

<p align="center">
  <a href="https://pub.dev/packages/fiber_app_network_media"><img src="https://img.shields.io/pub/v/fiber_app_network_media.svg" alt="pub version"></a>
  <a href="https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml"><img src="https://github.com/d-fiber/fiber_network_media/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://pub.dev/packages/fiber_app_network_media/score"><img src="https://img.shields.io/pub/points/fiber_app_network_media" alt="pub points"></a>
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-proprietary-lightgrey.svg" alt="License"></a>
</p>

<p align="center">
  <a href="https://pub.dev/documentation/fiber_app_network_media/latest/">API reference</a> |
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/app/example/lib/main.dart">Example</a> |
  <a href="https://github.com/d-fiber/fiber_network_media/blob/main/app/CHANGELOG.md">Changelog</a> |
  <a href="https://github.com/d-fiber/fiber_network_media">All the fiber_network_media packages</a>
</p>

The package keeps images only, and its files are not encrypted, so keep the images only the user may see in a store of your own. Listing and clearing what is kept belongs to the services, with [fiber_services_network_media](https://pub.dev/packages/fiber_services_network_media).

## Installation

```sh
flutter pub add fiber_app_network_media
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

See [`example/lib/main.dart`](https://github.com/d-fiber/fiber_network_media/blob/main/app/example/lib/main.dart) for an app with a time to live per image and a download the user starts, pauses and resumes.


## License

Copyright (C) 2026 Fiber. All rights reserved. The terms are in [LICENSE](https://github.com/d-fiber/fiber_network_media/blob/main/LICENSE).
