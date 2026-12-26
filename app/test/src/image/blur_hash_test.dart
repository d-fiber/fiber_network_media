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

import 'dart:math';

import 'dart:typed_data';

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/image/base83.dart';
import 'package:flutter_test/flutter_test.dart';

RgbaPixels _pixelsOf({required int width, required int height, required List<int> Function(int x, int y) color}) {
  final bytes = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final at = (y * width + x) * 4;
      bytes.setAll(at, [...color(x, y), 255]);
    }
  }
  return RgbaPixels(width: width, height: height, bytes: bytes);
}

void main() {
  test('a gradient gives the hash of the reference algorithm', () {
    // Arrange
    final pixels = _pixelsOf(width: 32, height: 24, color: (x, y) => [x * 8 % 256, y * 10 % 256, 128]);

    // Act
    final hash = BlurHash.of(pixels);

    // Assert
    expect(hash.value, 'LxH27k2swxX8mHWWjtf7gJfjfQfj');
  });

  test('a white square gives the hash of the reference algorithm', () {
    // Arrange
    final pixels = _pixelsOf(width: 4, height: 4, color: (_, _) => [255, 255, 255]);

    // Act
    final hash = BlurHash.of(pixels);

    // Assert
    expect(hash.value, 'L~TSUA~qfQ~q~q%MfQ%MfQfQfQfQ');
  });

  test('a checkerboard gives the hash of the reference algorithm', () {
    // Arrange
    final pixels = _pixelsOf(
      width: 16,
      height: 16,
      color: (x, y) => (x ~/ 4 + y ~/ 4).isEven ? [255, 0, 0] : [0, 0, 255],
    );

    // Act
    final hash = BlurHash.of(pixels);

    // Assert
    expect(hash.value, 'LLLjfL,efQ,e,e;vfQ|TfQfQfQfQ');
  });

  test('a hash of 4 by 3 components is 28 characters long and valid', () {
    // Arrange
    final pixels = _pixelsOf(width: 8, height: 8, color: (x, y) => [x * 30, y * 30, 0]);

    // Act
    final hash = BlurHash.of(pixels);

    // Assert
    expect(hash.value, hasLength(28));
    expect(hash.isValid, isTrue);
  });

  test('the hash of the readme of Wolt is valid', () {
    // Arrange
    const hash = BlurHash('LEHV6nWB2yk8pyo0adR*.7kCMdnj');

    // Act
    final isValid = hash.isValid;

    // Assert
    expect(isValid, isTrue);
  });

  test('a hash whose length does not match its components is invalid', () {
    // Arrange
    const hash = BlurHash('LEHV6nWB2yk8pyo0adR*.7kCMdn');

    // Act
    final isValid = hash.isValid;

    // Assert
    expect(isValid, isFalse);
    expect(hash.toPixels(), isNull);
  });

  test('a hash with a character outside base 83 is invalid', () {
    // Arrange
    const hash = BlurHash('LEHV6nWB2yk8pyo0adR*.7kCMd"j');

    // Act
    final isValid = hash.isValid;

    // Assert
    expect(isValid, isFalse);
  });

  test('a short text is not a hash', () {
    // Arrange
    const hash = BlurHash('L0');

    // Act
    final isValid = hash.isValid;

    // Assert
    expect(isValid, isFalse);
  });

  test('decoding gives 32 by 32 opaque pixels', () {
    // Arrange
    const hash = BlurHash('LEHV6nWB2yk8pyo0adR*.7kCMdnj');

    // Act
    final pixels = hash.toPixels();

    // Assert
    expect(pixels?.width, BlurHash.decodedSide);
    expect(pixels?.height, BlurHash.decodedSide);
    expect(pixels?.isComplete, isTrue);
    expect([for (var i = 3; i < (pixels?.bytes.length ?? 0); i += 4) pixels?.bytes[i]], everyElement(255));
  });

  test('decoding a flat color gives that color on average', () {
    // Arrange
    final pixels = _pixelsOf(width: 32, height: 32, color: (_, _) => [40, 120, 200]);
    final hash = BlurHash.of(pixels);

    // Act
    final decoded = hash.toPixels();

    // Assert
    final bytes = decoded?.bytes ?? Uint8List(0);
    double meanOf(int channel) {
      var sum = 0;
      for (var i = channel; i < bytes.length; i += 4) {
        sum += bytes[i];
      }
      return sum / (bytes.length / 4);
    }

    expect(meanOf(0), closeTo(40, 12));
    expect(meanOf(1), closeTo(120, 12));
    expect(meanOf(2), closeTo(200, 12));
  });

  test('a hash decoded then encoded again keeps its components', () {
    // Arrange
    const hash = BlurHash('LEHV6nWB2yk8pyo0adR*.7kCMdnj');

    // Act
    final again = BlurHash.of(hash.toPixels() ?? _pixelsOf(width: 1, height: 1, color: (_, _) => [0, 0, 0]));

    // Assert
    expect(again.value[0], hash.value[0]);
    expect(again.value, hasLength(hash.value.length));
  });

  test('base 83 reads back what it writes', () {
    // Arrange
    const value = 9934485;

    // Act
    final text = encodeBase83(value: value, length: 4);

    // Assert
    expect(text, 'HV6n');
    expect(decodeBase83(text), value);
    expect(decodeBase83('"'), isNull);
  });

  test('a hash whose average color is out of range is invalid and draws nothing', () {
    // Arrange
    const hashes = [BlurHash('00~~~~'), BlurHash('0~~~~~')];

    // Act
    final pixels = hashes.map((hash) => hash.toPixels()).toList();

    // Assert
    expect(hashes.map((hash) => hash.isValid), everyElement(isFalse));
    expect(pixels, everyElement(isNull));
  });

  test('a hash whose other component is out of range is invalid', () {
    // Arrange
    final valid = BlurHash.of(_pixelsOf(width: 8, height: 8, color: (x, y) => [x * 30, y * 30, 90]));
    final outOfRange = BlurHash('${valid.value.substring(0, 6)}~~${valid.value.substring(8)}');

    // Act
    final isValid = outOfRange.isValid;

    // Assert
    expect(valid.isValid, isTrue);
    expect(isValid, isFalse);
  });

  test('every hash the encoder writes is valid and draws', () {
    // Arrange
    final random = Random(162);
    final hashes = <BlurHash>[];

    // Act
    for (var round = 0; round < 200; round++) {
      final width = random.nextInt(12) + 1;
      final height = random.nextInt(12) + 1;
      hashes.add(
        BlurHash.of(
          _pixelsOf(
            width: width,
            height: height,
            color: (_, _) => [random.nextInt(256), random.nextInt(256), random.nextInt(256)],
          ),
        ),
      );
    }

    // Assert
    for (final hash in hashes) {
      expect(hash.isValid, isTrue, reason: hash.value);
      expect(hash.toPixels(), isNotNull, reason: hash.value);
    }
  });
}
