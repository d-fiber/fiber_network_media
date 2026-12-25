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

void main() {
  test('a value given again replaces the one of its name', () {
    // Arrange
    const extras = MediaExtras([MediaExtra(name: 'pages', value: '3')]);

    // Act
    final changed = extras.withValue(name: 'pages', value: '12').withValue(name: 'codec', value: 'avc1');

    // Assert
    expect(changed.integerOf('pages'), 12);
    expect(changed.valueOf('codec'), 'avc1');
    expect(changed.values, hasLength(2));
    expect(changed.valueOf('missing'), isNull);
  });

  test('the converter keeps every fact through the column', () {
    // Arrange
    const converter = MediaExtrasConverter();
    const extras = MediaExtras([MediaExtra(name: 'codec', value: 'avc1'), MediaExtra(name: 'pages', value: '12')]);

    // Act
    final readBack = converter.fromSql(converter.toSql(extras));

    // Assert
    expect(readBack, extras);
  });

  test('extras with a repeated name come back from the database as they were saved', () {
    // Arrange
    const converter = MediaExtrasConverter();
    const extras = MediaExtras([
      MediaExtra(name: 'tag', value: 'a'),
      MediaExtra(name: 'codec', value: 'avc1'),
      MediaExtra(name: 'tag', value: 'b'),
    ]);

    // Act
    final readBack = converter.fromSql(converter.toSql(extras));

    // Assert
    expect(readBack, extras);
  });

  test('extras of distinct names are kept as a JSON object of their names', () {
    // Arrange
    const converter = MediaExtrasConverter();
    const extras = MediaExtras([MediaExtra(name: 'codec', value: 'avc1'), MediaExtra(name: 'pages', value: '12')]);

    // Act
    final stored = converter.toSql(extras);

    // Assert
    expect(stored, '{"codec":"avc1","pages":"12"}');
  });

  test('a column that is neither an object nor a list is refused with a FormatException', () {
    // Arrange
    const converter = MediaExtrasConverter();

    // Act
    MediaExtras read() => converter.fromSql('12');

    // Assert
    expect(read, throwsFormatException);
  });

  test('a column written by 2.0.1, a JSON object of names, reads as it did', () {
    // Arrange
    const converter = MediaExtrasConverter();
    const written = '{"codec":"avc1","pages":"12","bitrate":128}';

    // Act
    final extras = converter.fromSql(written);

    // Assert
    expect(
      extras,
      const MediaExtras([
        MediaExtra(name: 'codec', value: 'avc1'),
        MediaExtra(name: 'pages', value: '12'),
        MediaExtra(name: 'bitrate', value: '128'),
      ]),
    );
  });
}
