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

import 'package:fiber_app_network_media/src/cache/ready_cache.dart';
import 'package:fiber_app_network_media/src/cache/settled_future.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:meta/meta.dart';

/// Sets the cache up the first time an image is asked, and disposes it.
///
/// An app that shows no image never reads the table nor the folder. A
/// setup that failed, as without a cache folder, is tried again by the
/// next image asked.
@internal
final class CacheSetup {
  final Future<ReadyCache> Function() _initialize;
  Future<ReadyCache>? _initializing;
  Future<void>? _setupSettled;
  ReadyCache? _ready;
  bool _isDisposed = false;

  /// The setup that runs [_initialize] when first asked.
  CacheSetup(this._initialize);

  /// The cache when it is set up already, `null` otherwise.
  ReadyCache? get ready => _ready;

  /// The cache once set up, set up now when it is not yet.
  ///
  /// Fails with the code `notInitialized` once [dispose] was called.
  Future<ReadyCache> cache() {
    if (_isDisposed) return Future<ReadyCache>.error(const NetworkImageException.notInitialized());
    return _initializing ?? _start();
  }

  /// Refuses every [cache] from now on, as the cache starts its disposal.
  void refuse() => _isDisposed = true;

  /// Refuses every [cache], waits for a setup that runs, then disposes the
  /// cache that is set up.
  Future<void> dispose() async {
    refuse();
    await _setupSettled;
    final ready = _ready;
    _ready = null;
    await ready?.dispose();
  }

  Future<ReadyCache> _start() {
    final initializing = _initializing = _initialize().then(
      (ready) => _ready = ready,
      onError: (Object error, StackTrace stackTrace) {
        _initializing = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _setupSettled = initializing.settled;
    return initializing;
  }
}
