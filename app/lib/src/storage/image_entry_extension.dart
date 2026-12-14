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

import 'package:fiber_app_network_media/src/download/image_version.dart';
import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_app_network_media/src/image/cached_image.dart';
import 'package:fiber_app_network_media/src/image/image_location.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:meta/meta.dart';

/// What the image cache reads in an entry of `fiber_network_media`: the version
/// the server gave the image, and the image it describes.
///
/// The cache stores only entries of the kind [MediaKind.image], with the
/// size and the blurhash of the image, and leaves the other facts empty.
@internal
extension ImageEntryExtension on MediaEntry {
  /// Whether this entry describes an image, which the image cache reads,
  /// rather than a medium another package keeps under the same URL.
  bool get isImage => kind == MediaKind.image;

  /// The version the server gave the image, sent back when it expired.
  ImageVersion get version => ImageVersion(etag: etag, lastModified: lastModified);

  /// The image this entry describes, read from [location].
  CachedImage toImage(ImageLocation location) => CachedImage(
    url: uri,
    location: location,
    byteSize: byteSize,
    createdAt: createdAt,
    expiresAt: expiresAt,
    contentType: mimeType,
    width: width,
    height: height,
    blurHash: switch (blurHash) {
      final hash? => BlurHash(hash),
      null => null,
    },
  );
}
