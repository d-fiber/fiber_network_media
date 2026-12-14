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

import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// The box of a `NetworkImageView`: [width] by [height] when both are given,
/// else the side given and the other from [aspectRatio], or from
/// [fallbackAspectRatio] while the size of the image is unknown, so that a
/// list keeps its layout while the image loads and a scrolling list never
/// gives it an infinite box.
@internal
final class ImageBox extends StatelessWidget {
  /// The width asked by the app, `null` to follow the image.
  final double? width;

  /// The height asked by the app, `null` to follow the image.
  final double? height;

  /// The width over the height of the image, `null` when unknown.
  final double? aspectRatio;

  /// The width over the height used while [aspectRatio] is unknown.
  final double fallbackAspectRatio;

  /// The image and its placeholder.
  final Widget child;

  /// The box of [child].
  const ImageBox({
    required this.width,
    required this.height,
    required this.aspectRatio,
    required this.fallbackAspectRatio,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = aspectRatio ?? fallbackAspectRatio;
    if (width == null || height == null) {
      return SizedBox(
        width: width,
        height: height,
        child: AspectRatio(aspectRatio: ratio, child: child),
      );
    }
    return SizedBox(width: width, height: height, child: child);
  }
}
