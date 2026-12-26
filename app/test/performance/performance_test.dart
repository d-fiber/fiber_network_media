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

@Tags(['performance'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/image/background_blur_hash.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cache_harness.dart';
import '../support/test_images.dart';
import '../support/widget_harness.dart';

RgbaPixels _noise({required int width, required int height}) {
  final random = math.Random(7);
  return RgbaPixels(
    width: width,
    height: height,
    bytes: Uint8List.fromList([
      for (var i = 0; i < width * height; i++) ...[random.nextInt(256), random.nextInt(256), random.nextInt(256), 255],
    ]),
  );
}

Future<ImageInfo> _firstFrameOf(ImageProvider<Object> provider) {
  final frame = Completer<ImageInfo>();
  provider
      .resolve(ImageConfiguration.empty)
      .addListener(ImageStreamListener((info, _) => frame.complete(info), onError: frame.completeError));
  return frame.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a cached image reaches its first frame within a few milliseconds', () async {
    // Arrange
    HttpOverrides.global = null;
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: await pngOf(width: 640, height: 480));
    final url = harness.server.url('/a.png');
    await harness.cache.image(url: url);
    final times = <int>[];

    // Act
    for (var i = 0; i < 20; i++) {
      PaintingBinding.instance.imageCache.clear();
      final stopwatch = Stopwatch()..start();
      final info = await _firstFrameOf(CachedImageProvider(url: url));
      stopwatch.stop();
      times.add(stopwatch.elapsedMicroseconds);
      info.dispose();
    }

    // Assert
    times.sort();
    debugPrint(
      'Cache hit to first frame of a 640x480 PNG: median '
      '${times[times.length ~/ 2] / 1000} ms, max ${times.last / 1000} ms',
    );
    expect(times[times.length ~/ 2], lessThan(100000));
    expect(harness.server.countOf('/a.png'), 1);
  });

  test('a blurhash of 32 by 32 pixels takes well under a millisecond', () async {
    // Arrange
    final pixels = _noise(width: 32, height: 32);
    for (var i = 0; i < 50; i++) {
      BlurHash.of(pixels);
    }
    final direct = Stopwatch()..start();

    // Act
    for (var i = 0; i < 1000; i++) {
      BlurHash.of(pixels);
    }
    direct.stop();
    final background = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      await blurHashInBackground(pixels);
    }
    background.stop();

    // Assert
    final perHash = direct.elapsedMicroseconds / 1000;
    final perIsolate = background.elapsedMicroseconds / 20;
    debugPrint(
      'Blurhash of 32x32: $perHash us to encode, ${perIsolate / 1000} ms '
      'through a background isolate, spawn included',
    );
    expect(perHash, lessThan(1000));
    expect(await blurHashInBackground(pixels), BlurHash.of(pixels));
  });

  test('a batch of the purge holds the UI isolate a few milliseconds', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final start = DateTime.utc(2026);
    harness.entries.all.save([
      for (var i = 0; i < 10000; i++)
        MediaEntry(
          id: MediaKey('$i'.padLeft(64, '0')),
          url: 'https://example.com/$i.png',
          byteSize: 1,
          fileName: MediaFileName('$i.png'),
          createdAt: start,
          lastUsedAt: start,
          expiresAt: start,
        ),
    ]);
    final entries = harness.entries;
    final stopwatch = Stopwatch()..start();

    // Act
    final rows = entries.all.expired(now: start.add(const Duration(days: 1)), limit: 500);
    entries.keys(rows.map((row) => row.id).toList());
    stopwatch.stop();

    // Assert
    debugPrint('One batch of the purge, 500 of 10000 rows: ${stopwatch.elapsedMicroseconds / 1000} ms');
    expect(rows, hasLength(500));
    expect(harness.entries.all.count(), 9500);
  });

  testWidgets('fifty downloads at once finish a few at a time, never all in one frame', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    final png = await tester.runAsync(() => pngOf(width: 256, height: 256));
    for (var i = 0; i < 50; i++) {
      harness.server.route(
        path: '/$i.png',
        route: (request) async {
          await Future<void>.delayed(Duration(milliseconds: 20 + i * 3));
          request.response.add(png ?? Uint8List(0));
          await request.response.close();
        },
      );
    }
    harness.server.serveBytes(path: '/warm.png', bytes: png ?? Uint8List(0));
    await tester.pumpWidget(inApp(NetworkImageView(url: harness.server.url('/warm.png'), width: 20, height: 20)));
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    const shortestRoute = Duration(milliseconds: 20);
    const slots = NetworkImageCacheOptions.defaultMaxConcurrentDownloads;
    final finished = <int>[];
    final bounds = <int>[];

    // Act
    await tester.pumpWidget(
      inApp(
        Wrap(
          children: [
            for (var i = 0; i < 50; i++) NetworkImageView(url: harness.server.url('/$i.png'), width: 20, height: 20),
          ],
        ),
      ),
    );
    while (harness.entries.all.count() < 51) {
      final before = harness.entries.all.count();
      final window = Stopwatch()..start();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      window.stop();
      await tester.pump(const Duration(milliseconds: 16));
      finished.add(harness.entries.all.count() - before);
      bounds.add(slots * (window.elapsed.inMicroseconds ~/ shortestRoute.inMicroseconds + 1));
    }

    // Assert
    debugPrint(
      '50 downloads at once: ${finished.length} frames, at most '
      '${finished.reduce(math.max)} finished in one, $slots slots',
    );
    for (var frame = 0; frame < finished.length; frame++) {
      expect(finished[frame], lessThanOrEqualTo(bounds[frame]), reason: 'frame $frame');
    }
    expect(finished.where((count) => count > 0).length, greaterThan(1));
  });
}
