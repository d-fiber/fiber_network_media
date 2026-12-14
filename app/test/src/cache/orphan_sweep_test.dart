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

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/cache/cache_environment.dart';
import 'package:fiber_app_network_media/src/image/background_blur_hash.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/cache_harness.dart';
import '../../support/gated_storage.dart';
import '../../support/test_images.dart';

Future<GatedStorage> _restartGated(CacheHarness harness) async {
  await NetworkImageCache.dispose();
  final storage = GatedStorage(harness.folder);
  NetworkImageCache.startWith(
    options: const NetworkImageCacheOptions(),
    environment: CacheEnvironment(
      client: harness.client,
      isOwningClient: false,
      storage: (_) => storage,
      encode: blurHashInBackground,
      openEntries: MediaEntries.inMemory,
    ),
  );
  return storage;
}

bool _isOnDisk(CachedImage image) => switch (image.location) {
  LocalImageFile(:final path) => File(path).existsSync(),
  RemoteImage() => false,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('the sweep keeps the file of a download renamed but whose entry is '
      'not saved yet', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final storage = await _restartGated(harness);
    harness.server.serveBytes(path: '/cover.png', bytes: await pngOf(width: 4, height: 4));
    final asking = harness.cache.image(url: harness.server.url('/cover.png'));
    final renamed = await storage.renamed;

    // Act
    storage.releaseListing();
    final listed = await storage.listed;
    await pumpEventQueue();
    storage.releaseSaving();
    final media = await asking;

    // Assert
    expect(listed, contains(renamed));
    expect(storage.deleted, isNot(contains(renamed)));
    expect(_isOnDisk(media), isTrue);
    expect(harness.server.countOf('/cover.png'), 1);
  });

  test('the sweep keeps the file of a download that saved its entry while '
      'the folder was listed', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final storage = await _restartGated(harness);
    harness.server.serveBytes(path: '/cover.png', bytes: await pngOf(width: 4, height: 4));
    final asking = harness.cache.image(url: harness.server.url('/cover.png'));
    final renamed = await storage.renamed;
    storage.releaseSaving();
    final media = await asking;
    await pumpEventQueue();

    // Act
    storage.releaseListing();
    final listed = await storage.listed;
    await pumpEventQueue();

    // Assert
    expect(listed, contains(renamed));
    expect(storage.deleted, isNot(contains(renamed)));
    expect(_isOnDisk(media), isTrue);
  });
}
