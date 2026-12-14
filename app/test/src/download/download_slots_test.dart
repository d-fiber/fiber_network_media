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

import 'package:fiber_app_network_media/src/download/download_slots.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _never() => Completer<void>().future;

void main() {
  test('the slots past the capacity wait for a release', () async {
    // Arrange
    final slots = DownloadSlots(2);
    await slots.take(_never());
    await slots.take(_never());
    var isThirdIn = false;

    // Act
    unawaited(slots.take(_never()).then((taken) => isThirdIn = taken));
    await pumpEventQueue();
    final isThirdInBeforeRelease = isThirdIn;
    slots.release();
    await pumpEventQueue();

    // Assert
    expect(isThirdInBeforeRelease, isFalse);
    expect(isThirdIn, isTrue);
    expect(slots.taken, 2);
  });

  test('the waiting downloads are served in the order they asked', () async {
    // Arrange
    final slots = DownloadSlots(1);
    await slots.take(_never());
    final order = <int>[];
    for (var i = 0; i < 3; i++) {
      unawaited(slots.take(_never()).then((_) => order.add(i)));
    }

    // Act
    for (var i = 0; i < 3; i++) {
      slots.release();
      await pumpEventQueue();
    }

    // Assert
    expect(order, [0, 1, 2]);
  });

  test('an abort while waiting takes no slot', () async {
    // Arrange
    final slots = DownloadSlots(1);
    await slots.take(_never());
    final abort = Completer<void>();
    final waiting = slots.take(abort.future);

    // Act
    abort.complete();

    // Assert
    expect(await waiting, isFalse);
    slots.release();
    expect(slots.taken, 0);
  });
}
