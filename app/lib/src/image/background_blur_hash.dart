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
import 'package:fiber_app_network_media/src/image/rgba_pixels.dart';
import 'package:flutter/foundation.dart';

/// Computes the blurhash of a small picture without making the UI wait,
/// as the cache does for each new image.
typedef BlurHashEncoder = Future<BlurHash> Function(RgbaPixels pixels);

/// The blurhash of [pixels], computed away from the UI thread, so that a
/// list that downloads many images keeps its frame rate.
///
/// A browser has no isolate a Flutter app can start, so there the hash is
/// computed on the UI thread, which takes well under a millisecond for the
/// 32 by 32 pixels the cache gives it.
@internal
Future<BlurHash> blurHashInBackground(RgbaPixels pixels) =>
    compute(_encode, pixels, debugLabel: 'network_image blurhash');

BlurHash _encode(RgbaPixels pixels) => BlurHash.of(pixels);
