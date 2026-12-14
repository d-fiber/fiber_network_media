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

import 'package:fiber_network_media/src/kind/media_kind.dart';
import 'package:meta/meta.dart';

/// How much of one kind the device keeps: how many entries, and the bytes
/// of their files.
///
/// A settings screen shows it, or a package decides from it what to
/// evict:
///
/// ```dart
/// for (final usage in entries.usage()) {
///   print('${usage.kind.name}: ${usage.count} files, ${usage.bytes} bytes');
/// }
/// ```
@immutable
final class MediaUsage {
  /// The kind counted.
  final MediaKind kind;

  /// The number of entries of [kind].
  final int count;

  /// The bytes of the files of [kind].
  final int bytes;

  /// The usage of [kind]: [count] entries of [bytes] bytes in all.
  const MediaUsage({required this.kind, required this.count, required this.bytes});

  @override
  bool operator ==(Object other) =>
      other is MediaUsage && other.kind == kind && other.count == count && other.bytes == bytes;

  @override
  int get hashCode => Object.hash(kind, count, bytes);

  @override
  String toString() => 'MediaUsage(${kind.name}: $count, $bytes bytes)';
}
