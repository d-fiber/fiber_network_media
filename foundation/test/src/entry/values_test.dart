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

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

/// A text the compiler cannot fold, so each value is built anew.
final String _width = int.parse('640').toString();

void main() {
  test('the extras of a medium read, replace and compare their values', () {
    // Arrange
    final extras = MediaExtras([
      MediaExtra(name: 'width', value: _width),
      const MediaExtra(name: 'codec', value: 'h264'),
    ]);

    // Act
    final replaced = extras.withValue(name: 'codec', value: 'av1');

    // Assert
    expect(extras.integerOf('width'), 640);
    expect(extras.integerOf('codec'), isNull);
    expect(extras.valueOf('height'), isNull);
    expect(replaced.valueOf('codec'), 'av1');
    expect(replaced, isNot(extras));
    expect(
      extras,
      MediaExtras([MediaExtra(name: 'width', value: _width), const MediaExtra(name: 'codec', value: 'h264')]),
    );
    expect(
      extras.hashCode,
      MediaExtras([MediaExtra(name: 'width', value: _width), const MediaExtra(name: 'codec', value: 'h264')]).hashCode,
    );
    expect(extras, isNot(const MediaExtras([])));
    expect(MediaExtra(name: 'width', value: _width).hashCode, MediaExtra(name: 'width', value: _width).hashCode);
    expect(extras.toString(), 'MediaExtras([MediaExtra(width: 640), MediaExtra(codec: h264)])');
  });

  test('the extras are stored as a JSON object', () {
    // Arrange
    const converter = MediaExtrasConverter();
    const extras = MediaExtras([MediaExtra(name: 'width', value: '640')]);

    // Act
    final stored = converter.toSql(extras);

    // Assert
    expect(stored, '{"width":"640"}');
    expect(converter.fromSql(stored), extras);
    expect(converter.fromSql('{"width":640}'), extras);
  });

  test('the usage of a kind compares by its content', () {
    // Arrange
    final count = int.parse('3');

    // Act
    final usage = MediaUsage(kind: MediaKind.image, count: count, bytes: 10);

    // Assert
    expect(usage, MediaUsage(kind: MediaKind.image, count: count, bytes: 10));
    expect(usage.hashCode, MediaUsage(kind: MediaKind.image, count: count, bytes: 10).hashCode);
    expect(usage, isNot(MediaUsage(kind: MediaKind.image, count: count, bytes: 11)));
    expect(usage.toString(), 'MediaUsage(image: 3, 10 bytes)');
  });

  test('a storage exception tells what failed', () {
    // Arrange
    const exceptions = [
      MediaStorageException(code: MediaStorageErrorCode.notPrepared),
      MediaStorageException(code: MediaStorageErrorCode.noFolder, cause: 'denied'),
      MediaStorageException(code: MediaStorageErrorCode.write, fileName: MediaFileName('a.jpg'), cause: 'full'),
    ];

    // Act
    final texts = exceptions.map((exception) => exception.toString()).toList();

    // Assert
    expect(texts, [
      'MediaStorageException: the files are used before prepare() succeeded.',
      'MediaStorageException: the folder of the files could not be created: denied',
      'MediaStorageException: a.jpg could not be written: full',
    ]);
  });
}
