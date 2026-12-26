// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'dart:io';
import 'dart:typed_data';

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/cache/cache_environment.dart';
import 'package:fiber_app_network_media/src/image/background_blur_hash.dart';
import 'package:fiber_app_network_media/src/storage/browser_image_storage.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../support/entries_in_memory.dart';
import '../../support/image_server.dart';
import '../../support/test_images.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late ImageServer server;
  late http.Client client;
  late MediaEntries entries;
  late Uint8List png;

  setUpAll(() async => png = await pngOf(width: 40, height: 20));

  setUp(() async {
    server = await ImageServer.start();
    client = http.Client();
    entries = MediaEntries();
    await entries.initialize(isInMemory: true);
    NetworkImageCache.startWith(
      options: const NetworkImageCacheOptions(),
      environment: CacheEnvironment(
        client: client,
        isOwningClient: false,
        storage: BrowserImageStorage.new,
        encode: blurHashInBackground,
        entriesFactory: entriesInMemory,
      ),
    );
  });

  tearDown(() async {
    await NetworkImageCache.dispose();
    await entries.dispose();
    client.close();
    await server.close();
  });

  test('in a browser an image stays at its URL with its blurhash', () async {
    // Arrange
    server.serveBytes(path: '/a.png', bytes: png);
    final url = server.url('/a.png');

    // Act
    final image = await NetworkImageCache.instance.image(url: url);

    // Assert
    expect(image.location, RemoteImage(url));
    expect(image.byteSize, 0);
    expect(image.width, 40);
    expect(image.blurHash?.isValid, isTrue);
  });

  test('in a browser a fresh image is not downloaded again', () async {
    // Arrange
    server.serveBytes(path: '/a.png', bytes: png);
    final url = server.url('/a.png');
    await NetworkImageCache.instance.image(url: url);

    // Act
    final again = await NetworkImageCache.instance.image(url: url);

    // Assert
    expect(server.countOf('/a.png'), 1);
    expect(again.blurHash?.isValid, isTrue);
  });

  test('in a browser the bytes of an image are read again from its URL', () async {
    // Arrange
    server.serveBytes(path: '/a.png', bytes: png);
    final url = server.url('/a.png');
    await NetworkImageCache.instance.image(url: url);

    // Act
    final buffer = await NetworkImageCache.instance.imageBytes(url);

    // Assert
    expect(buffer.length, png.length);
    expect(server.countOf('/a.png'), 2);
    buffer.dispose();
  });
}
