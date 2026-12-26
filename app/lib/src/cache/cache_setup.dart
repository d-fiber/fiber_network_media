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

import 'package:fiber_app_network_media/src/cache/open_cache.dart';
import 'package:fiber_app_network_media/src/cache/settled_future.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:meta/meta.dart';

/// Opens the cache the first time an image is asked, and closes it.
///
/// An app that shows no image never opens the table nor the folder. An
/// opening that failed, as without a cache folder, is tried again by the
/// next image asked.
@internal
final class CacheOpening {
  final Future<OpenCache> Function() _open;
  Future<OpenCache>? _opening;
  Future<void>? _openingSettled;
  OpenCache? _opened;
  bool _isClosed = false;

  /// The opening that runs the open function given when first asked.
  CacheOpening(this._open);

  /// The cache when it is open already, `null` otherwise.
  OpenCache? get opened => _opened;

  /// The open cache, opened now when it is not yet.
  ///
  /// Fails with the code `notInitialized` once [close] was called.
  Future<OpenCache> ready() {
    if (_isClosed) {
      return Future<OpenCache>.error(const NetworkImageException.notInitialized());
    }
    return _opening ?? _start();
  }

  /// Refuses every [ready] from now on, as the cache starts closing.
  void refuse() => _isClosed = true;

  /// Refuses every [ready], waits for an opening that runs, then closes
  /// the open cache.
  Future<void> close() async {
    refuse();
    await _openingSettled;
    final opened = _opened;
    _opened = null;
    await opened?.close();
  }

  Future<OpenCache> _start() {
    final opening = _opening = _open().then(
      (opened) => _opened = opened,
      onError: (Object error, StackTrace stackTrace) {
        _opening = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _openingSettled = opening.settled;
    return opening;
  }
}
