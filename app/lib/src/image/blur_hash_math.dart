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

import 'package:meta/meta.dart';

/// The linear value of each of the 256 values of a sRGB channel, read once
/// instead of a power per pixel.
@internal
final Float64List linearOfSrgb = Float64List.fromList([
  for (var value = 0; value < 256; value++) _toLinear(value / 255),
]);

/// The sRGB value, 0 to 255, of the linear [value], clamped to 0 to 1
/// first, rounded as the reference implementation of blurhash rounds it.
@internal
int srgbOfLinear(double value) {
  final clamped = value.clamp(0.0, 1.0);
  if (clamped <= 0.0031308) return (clamped * 12.92 * 255 + 0.5).truncate();
  return ((1.055 * math.pow(clamped, 1 / 2.4) - 0.055) * 255 + 0.5).truncate();
}

/// The square root of the magnitude of [value], with the sign of [value].
@internal
double signedSquareRoot(double value) {
  final magnitude = math.sqrt(value.abs());
  return value < 0 ? -magnitude : magnitude;
}

/// The square of [value], with the sign of [value].
@internal
double signedSquare(double value) => value < 0 ? -value * value : value * value;

/// The cosine of each of [count] components at each of [length] positions,
/// component after component: `cos(pi * component * position / length)`.
@internal
Float64List cosineTable({required int count, required int length}) {
  final cosines = Float64List(count * length);
  for (var component = 0; component < count; component++) {
    for (var position = 0; position < length; position++) {
      cosines[component * length + position] = math.cos(math.pi * component * position / length);
    }
  }
  return cosines;
}

double _toLinear(double value) => value <= 0.04045 ? value / 12.92 : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
