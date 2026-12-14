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

import 'package:clock/clock.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:flutter/foundation.dart';

/// Deletes what the cache no longer keeps, in the background: the expired
/// images, the files no entry holds, and the images used least recently
/// once the files are over their budget.
///
/// What goes is decided by the `MediaEviction` of `fiber_network_media`, over
/// the entries of the kind image only; this decides when. The steps run one
/// after the other, never two at once. Nothing is scheduled with a timer:
/// the cache runs every step when it opens, and the budget after each
/// download, with the expiry when it is due. A failure is reported to
/// `FlutterError.onError` and the next run goes on.
@internal
final class CacheUpkeep {
  /// How long the purge of the expired images waits between two runs after
  /// a download.
  static const Duration expiryInterval = Duration(days: 1);

  final MediaEviction _eviction;
  final int _maxBytes;
  Future<void> _running = Future<void>.value();
  bool _isBudgetQueued = false;
  DateTime? _lastExpiryRun;
  MediaKey? _spared;

  /// The upkeep of `eviction`, keeping the files under `maxBytes`.
  CacheUpkeep({required this._eviction, required this._maxBytes});

  /// Whether the purge of the expired images did not run for
  /// [expiryInterval], or the clock went back since it did, since a clock
  /// moved back makes the last run look like it never happened.
  bool get _isExpiryDue {
    final lastRun = _lastExpiryRun;
    if (lastRun == null) return true;
    final since = clock.now().difference(lastRun);
    return since.isNegative || since >= expiryInterval;
  }

  /// Runs every step, after the steps already queued.
  Future<void> runAll() => _queueRun(() async {
    await _purgeExpired();
    await _eviction.sweepOrphans();
    await _keepUnderBudget();
  });

  /// Keeps the files under their budget, and deletes the expired images
  /// when it is due, after the steps already queued. A call while one is
  /// queued joins it.
  ///
  /// The image [saved] was just given to its caller, so it stays, even
  /// larger than the budget, until the next download.
  Future<void> afterDownload(MediaKey saved) {
    _spared = saved;
    if (_isBudgetQueued) return _running;
    _isBudgetQueued = true;
    return _queueRun(() async {
      _isBudgetQueued = false;
      if (_isExpiryDue) {
        await _purgeExpired();
      }
      await _keepUnderBudget();
    });
  }

  /// Stops after the batch that runs, and completes once it ended.
  Future<void> close() {
    _eviction.stop();
    return _running;
  }

  Future<void> _purgeExpired() {
    _lastExpiryRun = clock.now();
    return _eviction.purgeExpired();
  }

  Future<void> _keepUnderBudget() => _eviction.keepUnder(maxBytes: _maxBytes, spared: _spared);

  Future<void> _queueRun(Future<void> Function() run) => _running = _running
      .then((_) async {
        if (!_eviction.isStopped) {
          await run();
        }
      })
      .catchError(_report);

  static void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'network_image',
      context: ErrorDescription('while deleting images the cache no longer keeps'),
    ),
  );
}
