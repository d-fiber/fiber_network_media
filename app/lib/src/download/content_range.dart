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

final RegExp _byteRange = RegExp(r'^bytes (\d+)-(\d+)/(\d+|\*)$');

/// The `Content-Range` of a 206: the first and the last byte sent, and the
/// size of the whole image.
///
/// A range whose last byte comes before its first, or past the end of the
/// image, is no range.
///
/// ```dart
/// ContentRange.parse('bytes 400-999/1000'); // start 400, end 999, total 1000
/// ContentRange.parse('bytes 400-999/*'); // start 400, end 999, total null
/// ContentRange.parse('bytes 400-100/1000'); // null
/// ```
@immutable
@internal
final class ContentRange {
  /// The position of the first byte sent.
  final int start;

  /// The position of the last byte sent.
  final int end;

  /// The size of the whole image, in bytes, `null` when the server wrote
  /// `*`.
  final int? total;

  /// The range of the bytes from [start] to [end] included, out of [total].
  const ContentRange({required this.start, required this.end, required this.total});

  /// The count of bytes sent.
  int get length => end - start + 1;

  /// Whether the range ends with the last byte of the image, or the size of
  /// the image is not known.
  bool get isToTheEnd => switch (total) {
    final total? => end + 1 == total,
    null => true,
  };

  /// The range [header] holds, `null` when it holds none the cache reads.
  static ContentRange? parse(String? header) {
    final match = _byteRange.firstMatch(header ?? '');
    final start = int.tryParse(match?.group(1) ?? '');
    final end = int.tryParse(match?.group(2) ?? '');
    if (start == null || end == null || end < start) return null;
    final total = int.tryParse(match?.group(3) ?? '');
    if (total != null && end >= total) return null;
    return ContentRange(start: start, end: end, total: total);
  }
}
