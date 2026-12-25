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

import 'package:fiber_app_network_media/src/download/content_range.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a range gives its start and the size of the whole media', () {
    // Act
    final range = ContentRange.parse('bytes 400-999/1000');

    // Assert
    expect(range?.start, 400);
    expect(range?.total, 1000);
  });

  test('a range of an unknown size gives no total', () {
    // Act
    final range = ContentRange.parse('bytes 400-999/*');

    // Assert
    expect(range?.start, 400);
    expect(range?.total, isNull);
  });

  test('a header that is not a range of bytes gives nothing', () {
    // Act
    final ranges = [ContentRange.parse(null), ContentRange.parse('items 1-2/3'), ContentRange.parse('bytes */1000')];

    // Assert
    expect(ranges, everyElement(isNull));
  });

  test('a range gives its end and the count of bytes it holds', () {
    // Act
    final range = ContentRange.parse('bytes 400-999/1000');

    // Assert
    expect(range?.end, 999);
    expect(range?.length, 600);
    expect(range?.isToTheEnd, isTrue);
  });

  test('a range that stops before the end of the media is not to the end', () {
    // Act
    final range = ContentRange.parse('bytes 100-199/1000');

    // Assert
    expect(range?.isToTheEnd, isFalse);
  });

  test('a range that ends before it starts, or past the end of the media, gives nothing', () {
    // Act
    final ranges = [ContentRange.parse('bytes 100-50/1000'), ContentRange.parse('bytes 100-1000/1000')];

    // Assert
    expect(ranges, everyElement(isNull));
  });
}
