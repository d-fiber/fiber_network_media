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

import 'package:fiber_app_network_media/src/image/base83.dart';
import 'package:fiber_app_network_media/src/image/blur_hash_decoder.dart';
import 'package:fiber_app_network_media/src/image/blur_hash_encoder.dart';
import 'package:fiber_app_network_media/src/image/rgba_pixels.dart';

/// The largest average color: 8 bits of red, green and blue.
const int _maxAverage = 0xFFFFFF;

/// The count of values of a component: 19 levels of red, green and blue.
const int _componentLevels = 19 * 19 * 19;

/// A blurhash: a few dozen characters that describe the colors of a
/// picture, drawn as a soft gradient while the picture itself loads.
///
/// Each image the cache keeps gets one, computed once and stored next to
/// the file, so that the next screen that shows the image draws its
/// placeholder in the first frame. A hash the server sends, or one the
/// app passes, is taken as it is.
///
/// The hashes of this package have 4 components across and 3 down, 28
/// characters, as most servers write them; [isValid] accepts any count of
/// components from 1 to 9 on each side.
///
/// ```dart
/// const hash = BlurHash('LEHV6nWB2yk8pyo0adR*.7kCMdnj');
/// hash.isValid; // true
/// final pixels = hash.toPixels(); // 32 by 32 pixels
/// ```
extension type const BlurHash(String value) implements Object {
  /// The side, in pixels, of the square [toPixels] draws: the gradient of
  /// a blurhash holds no detail that more pixels would show.
  static const int decodedSide = 32;

  /// The blurhash of [pixels], with 4 components across and 3 down.
  ///
  /// It reads every pixel, so give it a small picture: the cache decodes
  /// each image to at most 32 pixels on its longest side first, and
  /// computes the hash away from the UI thread.
  factory BlurHash.of(RgbaPixels pixels) => BlurHash(encodeBlurHash(pixels));

  /// Whether this hash can be drawn: its length matches the count of
  /// components its first character announces, every character is a digit
  /// of base 83, and every component is in its range: the average color
  /// fits in 24 bits, and each other component in 19 levels of each color.
  ///
  /// A hash a server sends is checked the same way, so that one out of
  /// range, such as `00~~~~`, is never kept nor drawn.
  bool get isValid {
    if (value.length < 6) return false;
    final sizeFlag = decodeBase83(value[0]);
    if (sizeFlag == null || !isBase83(value)) return false;
    final across = sizeFlag % 9 + 1;
    final down = sizeFlag ~/ 9 + 1;
    if (value.length != 4 + 2 * across * down) return false;
    if ((decodeBase83(value.substring(2, 6)) ?? _maxAverage + 1) > _maxAverage) return false;
    for (var start = 6; start < value.length; start += 2) {
      if ((decodeBase83(value.substring(start, start + 2)) ?? _componentLevels) >= _componentLevels) return false;
    }
    return true;
  }

  /// The gradient of this hash, [decodedSide] pixels on each side, opaque,
  /// `null` when this hash is not [isValid].
  ///
  /// It takes a fraction of a millisecond, so a placeholder can be decoded
  /// at the time it is first drawn.
  RgbaPixels? toPixels() => isValid ? decodeBlurHash(hash: value, side: decodedSide) : null;
}
