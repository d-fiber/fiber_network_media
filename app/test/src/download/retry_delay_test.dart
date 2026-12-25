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

import 'package:clock/clock.dart';
import 'package:fiber_app_network_media/src/download/retry_delay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a count of seconds is the wait', () {
    // Act
    final wait = retryDelayOf(' 120 ');

    // Assert
    expect(wait, const Duration(minutes: 2));
  });

  test('a date is the wait until then, and nothing once past', () {
    // Arrange
    final now = DateTime.utc(2026, 11, 2, 10);

    // Act
    final waits = withClock(
      Clock.fixed(now),
      () => [retryDelayOf('Mon, 02 Nov 2026 10:05:00 GMT'), retryDelayOf('Mon, 02 Nov 2026 09:00:00 GMT')],
    );

    // Assert
    expect(waits, [const Duration(minutes: 5), Duration.zero]);
  });

  test('a header missing, negative or unreadable asks no wait', () {
    // Act
    final waits = [retryDelayOf(null), retryDelayOf('-5'), retryDelayOf('soon')];

    // Assert
    expect(waits, everyElement(isNull));
  });

  test('a count of seconds past what a Duration holds asks the longest wait, never a negative one', () {
    // Act
    final waits = [retryDelayOf('9223372036854775807'), retryDelayOf('9300000000000')];

    // Assert
    const longest = Duration(seconds: 9223372036854);
    expect(waits, [longest, longest]);
  });
}
