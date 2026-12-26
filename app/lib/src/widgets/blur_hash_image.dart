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

import 'dart:ui' as ui;

import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_app_network_media/src/widgets/raw_pixels_codec.dart';
import 'package:fiber_parity/fiber_parity.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The gradient of a blurhash as an image, kept in the image cache of
/// Flutter under its hash, so that the placeholders of a list decode each
/// hash once.
///
/// The hash is decoded to 32 by 32 pixels, in a fraction of a millisecond,
/// and drawn stretched to the size of the image: a gradient shows no pixel
/// when it is scaled up.
///
/// ```dart
/// if (image.blurHash case final hash?) {
///   Image(image: BlurHashImage(hash), fit: BoxFit.cover);
/// }
/// ```
@immutable
final class BlurHashImage extends ImageProvider<BlurHashImage> with Parity {
  /// The blurhash drawn.
  final BlurHash hash;

  /// The image of [hash].
  const BlurHashImage(this.hash);

  @override
  Future<BlurHashImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture<BlurHashImage>(this);

  @override
  ImageStreamCompleter loadImage(BlurHashImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _codec(), scale: 1, debugLabel: 'BlurHashImage(${hash.value})');

  Future<ui.Codec> _codec() async {
    final pixels = hash.toPixels();
    if (pixels == null) {
      throw NetworkImageException.invalidBlurHash(hash.value);
    }
    return rawPixelsCodec(
      buffer: await ui.ImmutableBuffer.fromUint8List(pixels.bytes),
      width: pixels.width,
      height: pixels.height,
    );
  }

  @override
  void props(ParityProps props) => props..value(name: 'hash', value: hash);
}
