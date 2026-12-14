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

import 'package:fiber_network_media/gen/database/tables.g.dart';
import 'package:fiber_network_media/src/caching/media_cache_entries.dart';
import 'package:fiber_network_media/src/entry/media_entry.dart';
import 'package:fiber_network_media/src/entry/media_file_name.dart';
import 'package:fiber_network_media/src/entry/media_key.dart';
import 'package:fiber_network_media/src/entry/media_usage.dart';
import 'package:fiber_network_media/src/kind/media_kind.dart';

/// The entries of the media kept on the device, in the shared encrypted
/// database: every read and write of the table goes through here.
///
/// Open it once when your package starts, and close it when it stops. The
/// queries are synchronous and take a few microseconds, as every query of
/// `database` does, and each one reads an index (the key, the kind, the
/// expiry, the last use) or one aggregate, so none of them reads the whole
/// table however many media it holds.
///
/// Most reads take a [MediaKind]: a package that keeps videos counts,
/// evicts and clears its videos only, and leaves the images of another
/// package alone. Without a kind, a read covers every kind.
///
/// ```dart
/// final entries = await MediaEntries.open();
/// final entry = entries.find(MediaKey.of(url));
/// if (entry != null && !entry.isExpiredAt(DateTime.now())) {
///   entries.markUsed(keys: [entry.id], at: DateTime.now().toUtc());
/// }
/// entries.totalBytes(kind: MediaKind.video);
/// entries.close();
/// ```
final class MediaEntries implements MediaCacheEntries {
  final NetworkMediaCacheTables _tables;

  MediaEntries._(this._tables);

  /// Opens the entries in the database of the app, bringing the table up
  /// to date first, as when an app that kept images only gets the kinds.
  static Future<MediaEntries> open() async => MediaEntries._(await NetworkMediaCacheTables.open());

  /// Opens the entries in a database in memory, for a test: no file and no
  /// key of the device is touched.
  static Future<MediaEntries> inMemory() async => MediaEntries._(await NetworkMediaCacheTables.inMemory());

  /// The entry of [key], `null` when there is none.
  @override
  MediaEntry? find(MediaKey key) => _tables.entries.find(key);

  /// The entry of the medium of [url], `null` when there is none.
  @override
  MediaEntry? findByUrl(Uri url) => find(MediaKey.of(url));

  /// Writes [entry] over the entry of its key, or adds it.
  @override
  void save(MediaEntry entry) => _tables.entries.upsert(entry);

  /// Writes [entries] over the entries of their keys, or adds them, in
  /// one transaction.
  void saveAll(List<MediaEntry> entries) => _tables.transaction(() => _tables.entries.upsertAll(entries));

  /// Deletes the entries of [keys], skipping the ones not there.
  @override
  void delete(List<MediaKey> keys) {
    if (keys.isNotEmpty) {
      _tables.entries.deleteEach(keys);
    }
  }

  /// Deletes every entry of [kind], or every entry when [kind] is `null`.
  ///
  /// The files stay: delete them through your storage.
  @override
  void clear({MediaKind? kind}) {
    if (kind == null) {
      _tables.entries.all.entireTable().delete();
    } else {
      _tables.entries.where((entry) => entry.kind.eq(kind)).delete();
    }
  }

  /// Sets the last use of the entries of [keys] to [at], in one statement.
  @override
  void markUsed({required List<MediaKey> keys, required DateTime at}) {
    if (keys.isNotEmpty) {
      _tables.entries.where((entry) => entry.id.isIn(keys)).update((entry) => entry.lastUsedAt(at));
    }
  }

  /// At most [limit] entries of [kind] that expired before [now], the
  /// oldest expiry first; every kind when [kind] is `null`.
  @override
  List<MediaEntry> expired({required DateTime now, required int limit, MediaKind? kind}) => _tables.entries
      .where((entry) {
        entry.expiresAt.lt(now);
        if (kind != null) entry.kind.eq(kind);
        return entry;
      })
      .order(column: (entry) => entry.expiresAt)
      .limit(limit)
      .get();

  /// At most [limit] entries of [kind], the one used least recently first;
  /// every kind when [kind] is `null`.
  @override
  List<MediaEntry> leastRecentlyUsed({required int limit, MediaKind? kind}) => kind == null
      ? _tables.entries.order(column: (entry) => entry.lastUsedAt).limit(limit).get()
      : _tables.entries
            .where((entry) => entry.kind.eq(kind))
            .order(column: (entry) => entry.lastUsedAt)
            .limit(limit)
            .get();

  /// The number of entries of [kind], of every kind when it is `null`.
  int count({MediaKind? kind}) =>
      kind == null ? _tables.entries.all.count() : _tables.entries.where((entry) => entry.kind.eq(kind)).count();

  /// The size of the files of [kind], in bytes, of every kind when it is
  /// `null`.
  @override
  int totalBytes({MediaKind? kind}) => kind == null
      ? _tables.entries.all.sum((entry) => entry.byteSize)
      : _tables.entries.where((entry) => entry.kind.eq(kind)).sum((entry) => entry.byteSize);

  /// How many entries and bytes each kind holds, in the order of
  /// [MediaKind.values], the kinds without any entry left out.
  List<MediaUsage> usage() {
    final counts = {
      for (final group in _tables.entries.groupBy((entry) => entry.kind).count().get()) group.key: group.value,
    };
    final bytes = {
      for (final group in _tables.entries.groupBy((entry) => entry.kind).sum((entry) => entry.byteSize).get())
        group.key: group.value,
    };
    return [
      for (final kind in MediaKind.values)
        if (counts[kind] case final count?) MediaUsage(kind: kind, count: count, bytes: bytes[kind] ?? 0),
    ];
  }

  /// The names of the files the entries of [kind] hold, of every kind when
  /// it is `null`.
  @override
  List<MediaFileName> fileNames({MediaKind? kind}) => kind == null
      ? _tables.entries.all.select((entry) => entry.fileName).get()
      : _tables.entries.where((entry) => entry.kind.eq(kind)).select((entry) => entry.fileName).get();

  /// The names of the files the entries of [keys] hold, read through the
  /// index of the key.
  @override
  List<MediaFileName> fileNamesOf(List<MediaKey> keys) => keys.isEmpty
      ? const []
      : _tables.entries.where((entry) => entry.id.isIn(keys)).select((entry) => entry.fileName).get();

  /// Releases the lease of the table: no call is allowed after.
  @override
  void close() => _tables.close();
}
