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

import 'dart:typed_data';

import 'package:fiber_app_network_media/src/image/base83.dart';
import 'package:fiber_app_network_media/src/image/blur_hash_math.dart';
import 'package:fiber_app_network_media/src/image/rgba_pixels.dart';
import 'package:meta/meta.dart';

/// The gradient of [hash], a valid blurhash, as [side] by [side] opaque
/// pixels, written as the reference implementation of Wolt draws it.
@internal
RgbaPixels decodeBlurHash({required String hash, required int side}) {
  final sizeFlag = decodeBase83(hash[0]) ?? 0;
  final across = sizeFlag % 9 + 1;
  final down = sizeFlag ~/ 9 + 1;
  final maximum = ((decodeBase83(hash[1]) ?? 0) + 1) / 166;
  final colors = Float64List(across * down * 3);
  final dc = decodeBase83(hash.substring(2, 6)) ?? 0;
  colors[0] = linearOfSrgb[dc >> 16];
  colors[1] = linearOfSrgb[(dc >> 8) & 255];
  colors[2] = linearOfSrgb[dc & 255];
  for (var component = 1; component < across * down; component++) {
    final start = 4 + component * 2;
    final ac = decodeBase83(hash.substring(start, start + 2)) ?? 0;
    colors[component * 3] = _unquantise(ac ~/ (19 * 19)) * maximum;
    colors[component * 3 + 1] = _unquantise((ac ~/ 19) % 19) * maximum;
    colors[component * 3 + 2] = _unquantise(ac % 19) * maximum;
  }
  final columns = cosineTable(count: across, length: side);
  final rows = cosineTable(count: down, length: side);
  final bytes = Uint8List(side * side * 4);
  for (var y = 0; y < side; y++) {
    for (var x = 0; x < side; x++) {
      var red = 0.0;
      var green = 0.0;
      var blue = 0.0;
      for (var j = 0; j < down; j++) {
        final rowCosine = rows[j * side + y];
        for (var i = 0; i < across; i++) {
          final basis = columns[i * side + x] * rowCosine;
          final color = (j * across + i) * 3;
          red += colors[color] * basis;
          green += colors[color + 1] * basis;
          blue += colors[color + 2] * basis;
        }
      }
      final at = (y * side + x) * 4;
      bytes[at] = srgbOfLinear(red);
      bytes[at + 1] = srgbOfLinear(green);
      bytes[at + 2] = srgbOfLinear(blue);
      bytes[at + 3] = 255;
    }
  }
  return RgbaPixels(width: side, height: side, bytes: bytes);
}

double _unquantise(int value) => signedSquare((value - 9) / 9);
