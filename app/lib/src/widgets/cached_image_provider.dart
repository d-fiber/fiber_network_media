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
import 'dart:ui' as ui;

import 'package:fiber_app_network_media/src/cache/network_image_cache.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:fiber_parity/fiber_parity.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The image at a URL, read through `NetworkImageCache`: from its file
/// when it is kept, downloaded and kept otherwise.
///
/// It is keyed by its URL and its scale, so the image cache of Flutter
/// holds one decoded image per URL, whichever widget asked for it, and a
/// screen shown again draws it in its first frame. The file is handed to
/// the engine by its path, so its bytes never pass through the memory of
/// Dart.
///
/// An image whose file does not decode is removed from the cache, so that
/// the next request downloads it again. An image the services delete,
/// such as when a settings screen clears the cache, leaves the image cache
/// of Flutter too, at the scale 1 that `NetworkImageView` draws: it is
/// downloaded again the next time it is drawn, rather than drawn from
/// memory.
///
/// ```dart
/// Image(image: CachedImageProvider(url: url));
/// await precacheImage(CachedImageProvider(url: url), context);
/// ```
///
/// A provider cannot be told that its widget left, so a download started
/// here goes to its end. `NetworkImageView` stops the download of an
/// image scrolled away.
@immutable
final class CachedImageProvider extends ImageProvider<CachedImageProvider> with Parity {
  /// The URL of the image.
  final Uri url;

  /// How many pixels of the image make one logical pixel.
  final double scale;

  /// The image at [url], drawn at [scale] image pixels per logical pixel.
  const CachedImageProvider({required this.url, this.scale = 1});

  @override
  Future<CachedImageProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<CachedImageProvider>(this);

  @override
  ImageStreamCompleter loadImage(CachedImageProvider key, ImageDecoderCallback decode) {
    _followRemovals();
    return MultiFrameImageStreamCompleter(
      codec: _codec(decode),
      scale: scale,
      debugLabel: url.toString(),
      informationCollector: () => [DiagnosticsProperty<Uri>('URL', url)],
    );
  }

  Future<ui.Codec> _codec(ImageDecoderCallback decode) async {
    final cache = NetworkImageCache.instance;
    final buffer = await cache.imageBytes(url);
    try {
      return await decode(buffer);
    } on Object catch (error, stackTrace) {
      unawaited(cache.remove(url));
      throw NetworkImageException.undecodable(url: url, cause: error, causeStackTrace: stackTrace);
    }
  }

  /// Starts dropping the decoded images the services delete, with the
  /// first image decoded by the running cache: before it, the image cache
  /// of Flutter holds none of them.
  static void _followRemovals() {
    if (NetworkImageCache.isInitialized.value) {
      NetworkImageCache.instance.followRemovals(_forget);
    }
  }

  static void _forget(MediaRemoval removal) {
    final decoded = PaintingBinding.instance.imageCache;
    for (final url in removal.urlsOf(MediaKind.image)) {
      decoded.evict(CachedImageProvider(url: url));
    }
  }

  @override
  void props(ParityProps props) => props
    ..value(name: 'url', value: url)
    ..value(name: 'scale', value: scale);

  @override
  String toString() => 'CachedImageProvider($url, scale: $scale)';
}
