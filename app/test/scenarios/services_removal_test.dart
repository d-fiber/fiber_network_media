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

import 'dart:async';
import 'dart:io';

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cache_harness.dart';
import '../support/test_images.dart';

/// Decodes the image of [provider] into the image cache of Flutter.
Future<void> _decode(CachedImageProvider provider) {
  final frame = Completer<void>();
  provider
      .resolve(ImageConfiguration.empty)
      .addListener(
        ImageStreamListener((info, _) {
          info.dispose();
          frame.complete();
        }, onError: frame.completeError),
      );
  return frame.future;
}

/// The entry of [url], kept as [kind], as the services read it before they
/// delete it.
MediaEntry _entryOf({required Uri url, required MediaKind kind}) {
  final key = MediaKey.of(url);
  final now = DateTime.now().toUtc();
  return MediaEntry(
    id: key,
    url: url.toString(),
    kind: kind,
    byteSize: 1,
    fileName: MediaFileName('${key.value}.bin'),
    createdAt: now,
    lastUsedAt: now,
    expiresAt: now.add(const Duration(days: 1)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  tearDown(() => PaintingBinding.instance.imageCache.clear());

  test('an image the services remove leaves the decoded images', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/cover.png', bytes: await pngOf(width: 4, height: 4));
    final url = harness.server.url('/cover.png');
    final provider = CachedImageProvider(url: url);
    await _decode(provider);
    final decoded = PaintingBinding.instance.imageCache;
    final isDecodedBefore = decoded.containsKey(provider);

    // Act
    NetworkMediaChanges.announce(MediaRemoval([_entryOf(url: url, kind: MediaKind.image)]));

    // Assert
    expect(isDecodedBefore, isTrue);
    expect(decoded.containsKey(provider), isFalse);
  });

  test('a removed image is downloaded again when it is next drawn', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/cover.png', bytes: await pngOf(width: 4, height: 4));
    final url = harness.server.url('/cover.png');
    await _decode(CachedImageProvider(url: url));
    final entry = harness.entries.findByUrl(url)!;
    harness.entries.delete([entry.id]);

    // Act
    NetworkMediaChanges.announce(MediaRemoval([entry]));
    await _decode(CachedImageProvider(url: url));

    // Assert
    expect(harness.server.countOf('/cover.png'), 2);
  });

  test('a video of the same URL removed keeps the decoded image', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/cover.png', bytes: await pngOf(width: 4, height: 4));
    final url = harness.server.url('/cover.png');
    final provider = CachedImageProvider(url: url);
    await _decode(provider);

    // Act
    NetworkMediaChanges.announce(MediaRemoval([_entryOf(url: url, kind: MediaKind.video)]));

    // Assert
    expect(PaintingBinding.instance.imageCache.containsKey(provider), isTrue);
  });
}
