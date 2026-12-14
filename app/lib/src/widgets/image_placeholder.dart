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
import 'package:fiber_app_network_media/src/widgets/blur_hash_image.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// What a `NetworkImageView` draws while its image is not there: the widget the
/// app gave, else the gradient of [blurHash], else nothing.
@internal
final class ImagePlaceholder extends StatelessWidget {
  /// The blurhash of the image, `null` when none is known yet.
  final BlurHash? blurHash;

  /// How the gradient fills the box.
  final BoxFit fit;

  /// The placeholder the app gave, drawn in place of the gradient.
  final Widget? custom;

  /// The placeholder of an image whose blurhash is [blurHash], drawn with
  /// [fit], or [custom] when the app gave one.
  const ImagePlaceholder({required this.blurHash, required this.fit, required this.custom, super.key});

  @override
  Widget build(BuildContext context) {
    if (custom case final custom?) return custom;
    final hash = blurHash;
    if (hash == null || !hash.isValid) return const SizedBox.expand();
    return Image(image: BlurHashImage(hash), fit: fit, gaplessPlayback: true, excludeFromSemantics: true);
  }
}
