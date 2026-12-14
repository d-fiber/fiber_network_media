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

import 'package:flutter/foundation.dart';

/// A small picture as four bytes per pixel, red, green, blue and alpha,
/// row after row: what the blurhash encoder reads and the decoder writes.
///
/// ```dart
/// final pixels = RgbaPixels(width: 2, height: 1, bytes: Uint8List(8));
/// ```
@immutable
final class RgbaPixels {
  /// The number of pixels of each row, at least 1.
  final int width;

  /// The number of rows, at least 1.
  final int height;

  /// The pixels, red, green, blue then alpha for each one.
  final Uint8List bytes;

  /// The [width] by [height] pixels of [bytes], which holds
  /// `width * height * 4` bytes.
  const RgbaPixels({required this.width, required this.height, required this.bytes});

  /// Whether [bytes] holds exactly one value of each channel of each pixel.
  bool get isComplete => width > 0 && height > 0 && bytes.length == width * height * 4;
}
