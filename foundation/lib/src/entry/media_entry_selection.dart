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

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_network_media/gen/database/tables.g.dart';
import 'package:fiber_network_media/src/entry/media_entry.dart';
import 'package:fiber_network_media/src/entry/media_file_name.dart';
import 'package:fiber_network_media/src/entry/media_key.dart';
import 'package:meta/meta.dart';

/// Several entries of the media, chosen by `all`, `keys(keys)` or
/// `kind(kind)`: nothing runs until one of its operations is called.
///
/// Besides the operations of every selection (`get`, `stream`, `count`,
/// `exists`, `delete`), it marks its media as used, measures them, and
/// reads the ones an eviction deletes first:
///
/// ```dart
/// entries.keys([entry.id]).markUsed(DateTime.now().toUtc());
/// entries.kind(MediaKind.video).totalBytes();
/// entries.kind(MediaKind.video).oldestUsed(100);
/// entries.all.expired(now: DateTime.now(), limit: 100);
/// entries.kind(MediaKind.image).delete();
/// ```
sealed class MediaEntrySelection extends ListSelection<MediaEntry> {
  final TableClient<MediaEntry, MediaKey, MediaEntryWhere, MediaEntryUpdates, MediaEntry> _table;

  const MediaEntrySelection._(this._table);

  /// The entries that [filter] keeps, of [table].
  @internal
  const factory MediaEntrySelection.where({
    required TableClient<MediaEntry, MediaKey, MediaEntryWhere, MediaEntryUpdates, MediaEntry> table,
    required Filter<MediaEntryWhere> filter,
  }) = _FilteredMediaEntries;

  /// The rows of the selection.
  ListSelection<MediaEntry> get _rows;

  @override
  List<MediaEntry> get() => _rows.get();

  @override
  Stream<List<MediaEntry>> stream() => _rows.stream();

  @override
  int count() => _rows.count();

  @override
  bool exists() => _rows.exists();

  /// Deletes the selected entries.
  ///
  /// The files stay: delete them through your storage.
  @override
  void delete();

  /// Sets the last use of the selected entries to [at], in one statement.
  void markUsed(DateTime at);

  /// The size of the files of the selected entries, in bytes: what a
  /// budget is checked against.
  int totalBytes();

  /// The names of the files the selected entries hold.
  List<MediaFileName> fileNames();

  /// At most [limit] of the selected entries that expired before [now],
  /// the oldest expiry first.
  List<MediaEntry> expired({required DateTime now, required int limit});

  /// At most [limit] of the selected entries, the one used least recently
  /// first: the ones an eviction deletes first.
  List<MediaEntry> oldestUsed(int limit);
}

/// Every entry of the media: `entries.all`.
///
/// It also writes several entries at once:
///
/// ```dart
/// entries.all.save(fromServer);
/// entries.all.totalBytes();
/// entries.all.delete();
/// ```
final class AllMediaEntries extends MediaEntrySelection {
  final NetworkMediaCacheTables _tables;

  /// Every entry of the table of [tables].
  @internal
  AllMediaEntries(NetworkMediaCacheTables tables) : _tables = tables, super._(tables.entries);

  @override
  Query<MediaEntry, MediaEntryWhere, MediaEntryUpdates, MediaEntry> get _rows => _table.all;

  @override
  void delete() => _rows.delete().orThrow();

  @override
  void markUsed(DateTime at) => _rows.update((entry) => entry.lastUsedAt(at)).orThrow();

  @override
  int totalBytes() => _rows.sum((entry) => entry.byteSize);

  @override
  List<MediaFileName> fileNames() => _rows.select((entry) => entry.fileName).get();

  @override
  List<MediaEntry> expired({required DateTime now, required int limit}) =>
      _table.where((entry) => entry.expiresAt.lt(now)).order(column: (entry) => entry.expiresAt).limit(limit).get();

  @override
  List<MediaEntry> oldestUsed(int limit) => _table.order(column: (entry) => entry.lastUsedAt).limit(limit).get();

  /// Writes [entries] over the entries of their keys, or adds them, in one
  /// transaction.
  void save(List<MediaEntry> entries) => _tables.transaction(() => _table.all.save(entries).orThrow());
}

/// The entries a filter keeps: `entries.keys(keys)`, `entries.kind(kind)`.
final class _FilteredMediaEntries extends MediaEntrySelection {
  final Filter<MediaEntryWhere> _filter;

  const _FilteredMediaEntries({
    required TableClient<MediaEntry, MediaKey, MediaEntryWhere, MediaEntryUpdates, MediaEntry> table,
    required this._filter,
  }) : super._(table);

  @override
  FilteredQuery<MediaEntry, MediaEntryWhere, MediaEntryUpdates> get _rows => _table.where(_filter);

  @override
  void delete() => _rows.delete().orThrow();

  @override
  void markUsed(DateTime at) => _rows.update((entry) => entry.lastUsedAt(at)).orThrow();

  @override
  int totalBytes() => _rows.sum((entry) => entry.byteSize);

  @override
  List<MediaFileName> fileNames() => _rows.select((entry) => entry.fileName).get();

  @override
  List<MediaEntry> expired({required DateTime now, required int limit}) =>
      _rows.where((entry) => entry.expiresAt.lt(now)).order(column: (entry) => entry.expiresAt).limit(limit).get();

  @override
  List<MediaEntry> oldestUsed(int limit) => _rows.order(column: (entry) => entry.lastUsedAt).limit(limit).get();
}
