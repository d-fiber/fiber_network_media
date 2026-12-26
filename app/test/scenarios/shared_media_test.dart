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
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cache_harness.dart';
import '../support/eventually.dart';
import '../support/test_images.dart';

/// The entry of a video another package keeps at [url], [byteSize] bytes
/// long, used long ago.
MediaEntry _videoAt({required Uri url, int byteSize = 1}) {
  final key = MediaKey.of(url);
  final longAgo = DateTime.utc(2020);
  return MediaEntry(
    id: key,
    url: url.toString(),
    kind: MediaKind.video,
    mimeType: 'video/mp4',
    byteSize: byteSize,
    fileName: MediaFileName('${key.value}.mp4'),
    duration: const Duration(seconds: 30),
    createdAt: longAgo,
    lastUsedAt: longAgo,
    expiresAt: DateTime.utc(2100),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a clear deletes the images and leaves the videos of another '
      'package', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/cover.png', bytes: await pngOf(width: 4, height: 4));
    await harness.cache.image(url: harness.server.url('/cover.png'));
    final video = _videoAt(url: Uri.parse('https://example.com/clip.mp4'));
    harness.entries.save(video);

    // Act
    await harness.cache.clear();

    // Assert
    expect(harness.entries.kind(MediaKind.image).count(), 0);
    expect(harness.entries.key(video.id).get()?.kind, MediaKind.video);
  });

  test('a video kept under the URL of an image is never given as the '
      'image', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final url = harness.server.url('/cover.png');
    harness.server.serveBytes(path: '/cover.png', bytes: await pngOf(width: 4, height: 4));
    harness.entries.save(_videoAt(url: url));

    // Act
    final peeked = harness.cache.peek(url);
    final image = await harness.cache.image(url: url);

    // Assert
    expect(peeked, isNull);
    expect(image.width, 4);
    expect(harness.server.countOf('/cover.png'), 1);
    expect(harness.entries.key(MediaKey.of(url)).get()?.kind, MediaKind.image);
  });

  test('the budget of the images never evicts the media of another '
      'kind', () async {
    // Arrange
    final png = await pngOf(width: 4, height: 4);
    final harness = await CacheHarness.start(options: NetworkImageCacheOptions(maxBytes: png.length));
    final video = _videoAt(url: Uri.parse('https://example.com/clip.mp4'), byteSize: 1 << 30);
    harness.entries.save(video);
    for (final name in ['a', 'b']) {
      harness.server.serveBytes(path: '/$name.png', bytes: png);
    }

    // Act
    await harness.cache.image(url: harness.server.url('/a.png'));
    await harness.cache.image(url: harness.server.url('/b.png'));
    await eventually(condition: () => harness.entries.kind(MediaKind.image).count() == 1);

    // Assert
    expect(harness.entries.key(video.id).get(), isNotNull);
    expect(harness.entries.key(MediaKey.of(harness.server.url('/b.png'))).get(), isNotNull);
  });
}
