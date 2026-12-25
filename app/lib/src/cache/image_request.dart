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

import 'package:fiber_app_network_media/src/cache/ttl_limit.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:flutter/foundation.dart';

/// What a caller asked the cache for: one image, how long to keep it, and
/// the blurhash the caller already knows.
@immutable
@internal
final class ImageRequest {
  /// The URL of the image.
  final Uri url;

  /// The key of [url], which names its entry and its files.
  final MediaKey key;

  /// How long the image is kept once downloaded.
  final Duration ttl;

  /// The blurhash the caller knows, `null` to compute one.
  final BlurHash? blurHash;

  /// The image at [url], kept for [ttl], whose blurhash is [blurHash] when
  /// the caller knows it.
  ImageRequest({required this.url, required this.ttl, required this.blurHash}) : key = MediaKey.of(url);

  /// [blurHash] when it can be drawn, `null` otherwise.
  BlurHash? get validBlurHash => switch (blurHash) {
    final hash? when hash.isValid => hash,
    _ => null,
  };

  /// Throws a `NetworkImageException` unless the cache can serve this
  /// request: of code `invalidUrl` for a URL that is not `http` or
  /// `https`, of code `invalidOptions` for a [ttl] of zero or less, or one
  /// whose expiry would come after the last date a `DateTime` holds.
  void check() {
    if (!url.isScheme('http') && !url.isScheme('https')) {
      throw NetworkImageException.invalidUrl(url);
    }
    if (ttl <= Duration.zero) {
      throw NetworkImageException.invalidOptions('The ttl of $url is $ttl: give it a positive duration.');
    }
    if (outlivesTheLastDate(ttl)) {
      throw NetworkImageException.invalidOptions(
        'The ttl of $url is $ttl, so it would expire after the last date a DateTime holds: give it a shorter duration.',
      );
    }
  }
}
