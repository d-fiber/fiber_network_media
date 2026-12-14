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

import 'package:fiber_app_network_media/src/cache/network_image_cache.dart';
import 'package:meta/meta.dart';

/// Something a controller keeps in a cache for one URL, until it releases
/// it: the bytes of a paused download, or an image it shows.
///
/// A reservation remembers the cache it was made in, so that a controller
/// gives it back to that cache even after `NetworkImageCache.dispose` and
/// a new `NetworkImageCache.initialize`.
@internal
sealed class CacheReservation {
  /// The cache the reservation was made in.
  final NetworkImageCache cache;

  /// The URL reserved.
  final Uri url;

  CacheReservation({required this.cache, required this.url});

  /// Gives the reservation back. Calling it twice gives back twice, so a
  /// controller forgets a reservation once released.
  void release();
}

/// The bytes of the download of [url], kept for the resume of a paused
/// controller.
final class PartialClaim extends CacheReservation {
  /// Claims the bytes of the download of [url] in [cache].
  PartialClaim({required super.cache, required super.url}) {
    cache.claimPartial(url);
  }

  /// Gives the bytes back: once no claim is left and no download runs,
  /// the partial file is deleted.
  @override
  void release() => unawaited(cache.releasePartial(url).then<void>((_) {}, onError: (Object _) {}));
}

/// The image of [url], kept from the purge and from the budget while a
/// controller completed with it.
final class ImageHold extends CacheReservation {
  /// Holds the image of [url] in [cache].
  ImageHold({required super.cache, required super.url}) {
    cache.hold(url);
  }

  @override
  void release() => cache.releaseHold(url);
}
