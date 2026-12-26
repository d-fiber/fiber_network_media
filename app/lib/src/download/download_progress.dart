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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:flutter/foundation.dart';

/// How far the download of an image went, as
/// `NetworkImageCache.progressOf` gives it after each chunk.
///
/// ```dart
/// cache.progressOf(url).listen((progress) {
///   final fraction = progress.fraction;
///   label.text = fraction == null
///       ? '${progress.receivedBytes} bytes'
///       : '${(fraction * 100).round()} %';
/// });
/// ```
@immutable
final class DownloadProgress with Parity {
  /// The bytes received so far, a resumed download counting the bytes
  /// kept before its pause.
  final int receivedBytes;

  /// The bytes of the whole image, as the server announced them in its
  /// `Content-Length`, `null` when it did not announce one.
  final int? totalBytes;

  /// The progress of a download that received [receivedBytes] of
  /// [totalBytes].
  const DownloadProgress({required this.receivedBytes, required this.totalBytes});

  /// [receivedBytes] over [totalBytes], from 0 to 1, `null` without a
  /// [totalBytes].
  double? get fraction => switch (totalBytes) {
    final int total when total > 0 => (receivedBytes / total).clamp(0, 1).toDouble(),
    _ => null,
  };

  @override
  void props(ParityProps props) => props
    ..value(name: 'receivedBytes', value: receivedBytes)
    ..value(name: 'totalBytes', value: totalBytes);
}
