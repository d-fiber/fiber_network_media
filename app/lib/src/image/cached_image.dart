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

import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_app_network_media/src/image/image_location.dart';
import 'package:fiber_parity/fiber_parity.dart';
import 'package:flutter/foundation.dart';

/// An image the cache holds: where to read it, and what was learned when it
/// was downloaded.
///
/// `NetworkImageCache.image` gives one, and `NetworkImageCache.peek` gives
/// the one already stored at once, without waiting:
///
/// ```dart
/// final image = await NetworkImageCache.instance.image(url: url);
/// print('${image.width} by ${image.height}, ${image.blurHash}');
/// ```
@immutable
final class CachedImage with Parity {
  /// The URL the image was asked for.
  final Uri url;

  /// Where the bytes are: a file on the device, or the URL in a browser.
  final ImageLocation location;

  /// The size of the file, in bytes, zero in a browser, which keeps no
  /// file.
  final int byteSize;

  /// When the image was first stored.
  final DateTime createdAt;

  /// When the image stops being given without asking the server again.
  final DateTime expiresAt;

  /// The `Content-Type` the server sent, `null` when it sent none.
  final String? contentType;

  /// The width of the image, in pixels, `null` when it could not be read.
  final int? width;

  /// The height of the image, in pixels, `null` when it could not be read.
  final int? height;

  /// The blurhash of the image, `null` when it could not be computed, as
  /// in a browser when the server does not open the image to CORS.
  final BlurHash? blurHash;

  /// The image of [url], read from [location].
  const CachedImage({
    required this.url,
    required this.location,
    required this.byteSize,
    required this.createdAt,
    required this.expiresAt,
    this.contentType,
    this.width,
    this.height,
    this.blurHash,
  });

  /// The width over the height, `null` without both.
  double? get aspectRatio {
    final width = this.width;
    final height = this.height;
    if (width == null || height == null || height == 0) return null;
    return width / height;
  }

  @override
  void props(ParityProps props) => props
    ..value(name: 'url', value: url)
    ..value(name: 'location', value: location)
    ..value(name: 'byteSize', value: byteSize)
    ..value(name: 'createdAt', value: createdAt)
    ..value(name: 'expiresAt', value: expiresAt)
    ..value(name: 'contentType', value: contentType)
    ..value(name: 'width', value: width)
    ..value(name: 'height', value: height)
    ..value(name: 'blurHash', value: blurHash);
}
