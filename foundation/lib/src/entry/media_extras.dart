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

import 'dart:convert';

import 'package:fiber_database/fiber_database.dart';
import 'package:meta/meta.dart';

/// One fact about a medium that no column of the table holds, such as the
/// codec of a video or the page count of a PDF.
///
/// ```dart
/// const MediaExtra(name: 'codec', value: 'avc1');
/// ```
@immutable
final class MediaExtra {
  /// What the fact is, such as `codec`.
  final String name;

  /// The fact, as text.
  final String value;

  /// The fact [name] whose value is [value].
  const MediaExtra({required this.name, required this.value});

  @override
  bool operator ==(Object other) => other is MediaExtra && other.name == name && other.value == value;

  @override
  int get hashCode => Object.hash(name, value);

  @override
  String toString() => 'MediaExtra($name: $value)';
}

/// The facts about a medium that no column of the table holds.
///
/// The common facts have columns of their own: the size of a picture, the
/// duration of a video or a sound, the bit rate and the channels of a
/// sound. A kind that needs more, such as the codec of a video or the
/// page count of a document, keeps it here, so that a new fact never needs
/// a migration of the table. Each name holds one value; [withValue]
/// replaces the value of a name already there.
///
/// ```dart
/// final extras = const MediaExtras([
///   MediaExtra(name: 'codec', value: 'avc1'),
/// ]).withValue(name: 'pages', value: '12');
///
/// extras.valueOf('pages'); // '12'
/// ```
@immutable
final class MediaExtras {
  /// The facts, in the order they were added.
  final List<MediaExtra> values;

  /// The facts [values].
  const MediaExtras(this.values);

  /// The value of the fact [name], `null` when there is none.
  String? valueOf(String name) {
    for (final extra in values) {
      if (extra.name == name) return extra.value;
    }
    return null;
  }

  /// The value of the fact [name] read as an integer, `null` when there is
  /// none or it is not an integer.
  int? integerOf(String name) => int.tryParse(valueOf(name) ?? '');

  /// These facts, with [value] for [name], in place of the value it had.
  MediaExtras withValue({required String name, required String value}) => MediaExtras([
    for (final extra in values)
      if (extra.name != name) extra,
    MediaExtra(name: name, value: value),
  ]);

  @override
  bool operator ==(Object other) =>
      other is MediaExtras &&
      other.values.length == values.length &&
      Iterable<int>.generate(values.length).every((index) => other.values[index] == values[index]);

  @override
  int get hashCode => Object.hashAll(values);

  @override
  String toString() => 'MediaExtras($values)';
}

/// Keeps [MediaExtras] in one text column, as a JSON object of their
/// names and values, or as a JSON list of `[name, value]` pairs when a name
/// comes more than once, so that no fact is lost.
final class MediaExtrasConverter extends ColumnConverter<MediaExtras, String> {
  /// The converter of the column.
  const MediaExtrasConverter();

  @override
  String toSql(MediaExtras value) {
    final names = value.values.map((extra) => extra.name).toList();
    final isEveryNameUnique = names.every((name) => names.indexOf(name) == names.lastIndexOf(name));
    return isEveryNameUnique
        ? jsonEncode({for (final extra in value.values) extra.name: extra.value})
        : jsonEncode(value.values.map((extra) => [extra.name, extra.value]).toList());
  }

  /// Reads the facts [value] holds, written as a JSON object or as a JSON
  /// list of `[name, value]` pairs.
  ///
  /// Throws a [FormatException] for any other JSON.
  @override
  MediaExtras fromSql(String value) => switch (jsonDecode(value)) {
    final Map<String, Object?> names => MediaExtras(
      names.entries.map((entry) => MediaExtra(name: entry.key, value: '${entry.value}')).toList(),
    ),
    final List<Object?> pairs => MediaExtras(pairs.map((pair) => _extraOf(pair: pair, source: value)).toList()),
    _ => throw FormatException('The extras of a medium are neither a JSON object nor a JSON list.', value),
  };

  static MediaExtra _extraOf({required Object? pair, required String source}) => switch (pair) {
    [final Object? name, final Object? stored] => MediaExtra(name: '$name', value: '$stored'),
    _ => throw FormatException('An extra of a medium is not a [name, value] pair.', source),
  };
}
