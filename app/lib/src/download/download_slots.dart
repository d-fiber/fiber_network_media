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
import 'dart:collection';

import 'package:meta/meta.dart';

/// The downloads allowed to run at once: the others wait their turn, the
/// first asked first served.
///
/// Fifty images on one screen would otherwise open fifty connections at
/// once, each one slower than if they took turns, and the first image
/// would arrive last.
@internal
final class DownloadSlots {
  /// How many downloads run at once.
  final int capacity;
  final Queue<Completer<bool>> _waiting = Queue<Completer<bool>>();
  int _taken = 0;

  /// Slots for [capacity] downloads at once, at least 1.
  DownloadSlots(this.capacity);

  /// How many downloads run now.
  int get taken => _taken;

  /// Takes a slot once one is free, `true`, or `false` when [abort]
  /// completes first, in which case no slot is taken.
  Future<bool> take(Future<void> abort) {
    if (_taken < capacity) {
      _taken++;
      return Future<bool>.value(true);
    }
    final waiter = Completer<bool>();
    _waiting.add(waiter);
    unawaited(
      abort.then((_) {
        if (_waiting.remove(waiter)) {
          waiter.complete(false);
        }
      }),
    );
    return waiter.future;
  }

  /// Gives back a slot taken with [take], handing it to the first waiting
  /// download.
  void release() {
    if (_waiting.isEmpty) {
      _taken--;
      return;
    }
    _waiting.removeFirst().complete(true);
  }
}
