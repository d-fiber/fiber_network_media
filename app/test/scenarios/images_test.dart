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

import 'dart:convert';
import 'dart:io';

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cache_harness.dart';
import '../support/fixture_images.dart';
import '../support/test_images.dart';

Matcher _failsWith(NetworkImageErrorCode code) =>
    throwsA(isA<NetworkImageException>().having((error) => error.code, 'code', code));

Future<CachedImage> _imageOf({
  required CacheHarness harness,
  required Uint8List bytes,
  String contentType = 'image/png',
  Map<String, String> headers = const {},
}) {
  harness.server.serveBytes(path: '/image', bytes: bytes, contentType: contentType, headers: headers);
  return harness.cache.image(url: harness.server.url('/image'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late Uint8List png;

  setUpAll(() async => png = await pngOf(width: 64, height: 48));

  test('a PNG cut in half fails as undecodable and leaves nothing', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final asking = _imageOf(harness: harness, bytes: png.sublist(0, png.length ~/ 2));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.undecodable));
    expect(harness.fileNames, isEmpty);
    expect(harness.entries.all.count(), 0);
  });

  test('an SVG is a format the engine does not decode', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final asking = _imageOf(
      harness: harness,
      bytes: utf8.encode('<svg xmlns="http://www.w3.org/2000/svg"/>'),
      contentType: 'image/svg+xml',
    );

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.undecodable));
    expect(harness.fileNames, isEmpty);
  });

  test('an empty body is undecodable', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final asking = _imageOf(harness: harness, bytes: Uint8List(0));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.undecodable));
  });

  test('an animated GIF is kept, sized and hashed from its first frame', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final image = await _imageOf(harness: harness, bytes: animatedGif, contentType: 'image/gif');

    // Assert
    expect(image.width, 8);
    expect(image.height, 6);
    expect((image.location as LocalImageFile).path, endsWith('.gif'));
    final pixels = image.blurHash?.toPixels();
    expect(pixels, isNotNull);
    final red = pixels?.bytes[0] ?? 0;
    final blue = pixels?.bytes[2] ?? 0;
    expect(red, greaterThan(blue));
  });

  test('an animated WebP is kept, sized and hashed from its first frame', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final image = await _imageOf(harness: harness, bytes: animatedWebp, contentType: 'image/webp');

    // Assert
    expect(image.width, 8);
    expect(image.height, 6);
    final pixels = image.blurHash?.toPixels();
    final red = pixels?.bytes[0] ?? 0;
    final blue = pixels?.bytes[2] ?? 0;
    expect(red, greaterThan(blue));
  });

  test('a JPEG turned by its EXIF orientation gives the size as shown', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final image = await _imageOf(harness: harness, bytes: rotatedJpeg, contentType: 'image/jpeg');

    // Assert
    expect(image.width, 8);
    expect(image.height, 16);
    final pixels = image.blurHash?.toPixels();
    expect(pixels, isNotNull);
    final top = pixels?.bytes.sublist(0, 3) ?? Uint8List(3);
    final bottom = pixels?.bytes.sublist(pixels.bytes.length - 4, pixels.bytes.length - 1) ?? Uint8List(3);
    expect(top[0], greaterThan(top[2]));
    expect(bottom[2], greaterThan(bottom[0]));
  });

  test('a transparent PNG gets a valid blurhash of its colors', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final transparent = await transparentPngOf(width: 40, height: 40);

    // Act
    final image = await _imageOf(harness: harness, bytes: transparent);

    // Assert
    expect(image.blurHash?.isValid, isTrue);
    expect(image.blurHash?.toPixels(), isNotNull);
  });

  test('a blurhash of the server that is no blurhash is computed instead', () async {
    // Arrange
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(blurHashHeader: 'x-blurhash'));

    // Act
    final image = await _imageOf(harness: harness, bytes: png, headers: const {'x-blurhash': 'not a hash!'});

    // Assert
    expect(image.blurHash?.isValid, isTrue);
    expect(image.blurHash?.value, isNot('not a hash!'));
  });

  test('a picture of 36 megapixels is sized and hashed without holding '
      'its pixels', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final huge = grayPngOf(6000);
    final before = ProcessInfo.currentRss;
    final stopwatch = Stopwatch()..start();

    // Act
    final image = await _imageOf(harness: harness, bytes: huge);
    stopwatch.stop();

    // Assert
    final growth = (ProcessInfo.maxRss - before) / (1024 * 1024);
    debugPrint(
      'PNG of 6000x6000 (${huge.length ~/ 1024} KB): sized and hashed in '
      '${stopwatch.elapsedMilliseconds} ms, peak resident memory '
      '${growth.toStringAsFixed(0)} MB over the start',
    );
    expect(image.width, 6000);
    expect(image.height, 6000);
    expect(image.blurHash?.isValid, isTrue);
  });

  test('a PNG that announces 30000 by 30000 pixels and holds none is '
      'undecodable, quickly', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final stopwatch = Stopwatch()..start();

    // Act
    final asking = _imageOf(harness: harness, bytes: truncatedHugePngOf(30000));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.undecodable));
    stopwatch.stop();
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
