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

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fiber_app_network_media/src/image/base83.dart';
import 'package:fiber_app_network_media/src/image/blur_hash_math.dart';
import 'package:fiber_app_network_media/src/image/rgba_pixels.dart';
import 'package:meta/meta.dart';

/// The number of components of the hashes this package writes, across.
const int _across = 4;

/// The number of components of the hashes this package writes, down.
const int _down = 3;

/// The blurhash of [pixels], with 4 components across and 3 down, written
/// as the reference implementation of Wolt writes it, the largest
/// magnitude of the AC components included.
///
/// The cosines of each column and each row are computed once, and the
/// linear value of each channel is read from a table, so a picture of 32
/// by 32 pixels takes a few hundred microseconds.
@internal
String encodeBlurHash(RgbaPixels pixels) {
  final width = pixels.width;
  final height = pixels.height;
  final columns = cosineTable(count: _across, length: width);
  final rows = cosineTable(count: _down, length: height);
  final factors = Float64List(_across * _down * 3);
  final bytes = pixels.bytes;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final at = (y * width + x) * 4;
      final red = linearOfSrgb[bytes[at]];
      final green = linearOfSrgb[bytes[at + 1]];
      final blue = linearOfSrgb[bytes[at + 2]];
      for (var j = 0; j < _down; j++) {
        final rowCosine = rows[j * height + y];
        for (var i = 0; i < _across; i++) {
          final basis = columns[i * width + x] * rowCosine;
          final factor = (j * _across + i) * 3;
          factors[factor] += basis * red;
          factors[factor + 1] += basis * green;
          factors[factor + 2] += basis * blue;
        }
      }
    }
  }
  final scale = 1 / (width * height);
  for (var index = 0; index < factors.length; index++) {
    final normalisation = index < 3 ? 1 : 2;
    factors[index] *= normalisation * scale;
  }
  return _write(factors);
}

String _write(Float64List factors) {
  final hash = StringBuffer(encodeBase83(value: (_across - 1) + (_down - 1) * 9, length: 1));
  var maximum = 0.0;
  for (var index = 3; index < factors.length; index++) {
    maximum = math.max(maximum, factors[index].abs());
  }
  final quantisedMaximum = (maximum * 166 - 0.5).floor().clamp(0, 82);
  final scale = (quantisedMaximum + 1) / 166;
  hash
    ..write(encodeBase83(value: factors.length > 3 ? quantisedMaximum : 0, length: 1))
    ..write(
      encodeBase83(
        value: (srgbOfLinear(factors[0]) << 16) + (srgbOfLinear(factors[1]) << 8) + srgbOfLinear(factors[2]),
        length: 4,
      ),
    );
  for (var index = 3; index < factors.length; index += 3) {
    final red = _quantise(factors[index] / scale);
    final green = _quantise(factors[index + 1] / scale);
    final blue = _quantise(factors[index + 2] / scale);
    hash.write(encodeBase83(value: red * 19 * 19 + green * 19 + blue, length: 2));
  }
  return hash.toString();
}

int _quantise(double value) => (signedSquareRoot(value) * 9 + 9.5).floor().clamp(0, 18);
