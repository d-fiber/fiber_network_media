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
import 'package:fiber_network_media/src/entry/media_cache_entries.dart';
import 'package:fiber_network_media/src/entry/media_entry.dart';
import 'package:fiber_network_media/src/entry/media_entry_selection.dart';
import 'package:fiber_network_media/src/entry/media_key.dart';
import 'package:fiber_network_media/src/entry/media_usage.dart';
import 'package:fiber_network_media/src/kind/media_kind.dart';
import 'package:fiber_observable/fiber_observable.dart';

/// The entries of the media kept on the device, in the shared encrypted
/// database: every read and write of the table goes through here.
///
/// Build it and await [initialize] once when your package starts, and
/// [dispose] it when it stops. The queries are synchronous and take a few
/// microseconds, as every query of `database` does, and each one reads an
/// index (the key, the kind, the expiry, the last use) or one aggregate, so
/// none of them reads the whole table however many media it holds.
///
/// A read names its entries with a selector, then says what to do with
/// them. Select a [kind]: a package that keeps videos counts, evicts and
/// clears its videos only, and leaves the images of another package alone.
/// [all] covers every kind.
///
/// ```dart
/// final entries = MediaEntries();
/// await entries.initialize();
/// final entry = entries.key(MediaKey.of(url)).get();
/// if (entry != null && !entry.isExpiredAt(DateTime.now())) {
///   entries.keys([entry.id]).markUsed(DateTime.now().toUtc());
/// }
/// entries.kind(MediaKind.video).totalBytes();
/// await entries.dispose();
/// ```
final class MediaEntries with Initializable implements MediaCacheEntries {
  final NetworkMediaCacheTables _tables = NetworkMediaCacheTables();

  /// The entries, which read nothing until [initialize].
  MediaEntries();

  @override
  Future<void> initialize({bool isInMemory = false}) => initializing(() => _tables.initialize(isInMemory: isInMemory));

  @override
  AllMediaEntries get all {
    checkInitialized();
    return AllMediaEntries(_tables);
  }

  @override
  KeySelection<MediaEntry> key(MediaKey key) => KeySelection.of(_entries.key(key));

  @override
  KeySelection<MediaEntry> url(Uri url) => key(MediaKey.of(url));

  @override
  MediaEntrySelection keys(List<MediaKey> keys) =>
      MediaEntrySelection.where(table: _entries, filter: (entry) => entry.id.isIn(keys));

  @override
  MediaEntrySelection kind(MediaKind kind) =>
      MediaEntrySelection.where(table: _entries, filter: (entry) => entry.kind.eq(kind));

  @override
  void save(MediaEntry entry) => _entries.save(entry).orThrow();

  /// How many entries and bytes each kind holds, in the order of
  /// [MediaKind.values], the kinds without any entry left out.
  ///
  /// ```dart
  /// entries.usage(); // [MediaUsage(image: 120, 4812345 bytes), ...]
  /// ```
  List<MediaUsage> usage() {
    final counts = {for (final group in _entries.groupBy((entry) => entry.kind).count().get()) group.key: group.value};
    final bytes = {
      for (final group in _entries.groupBy((entry) => entry.kind).sum((entry) => entry.byteSize).get())
        group.key: group.value,
    };
    return [
      for (final kind in MediaKind.values)
        if (counts[kind] case final count?) MediaUsage(kind: kind, count: count, bytes: bytes[kind] ?? 0),
    ];
  }

  @override
  Future<void> dispose() => disposing(_tables.dispose);

  /// The table of the entries, once [initialize] completed.
  TableClient<MediaEntry, MediaKey, MediaEntryWhere, MediaEntryUpdates, MediaEntry> get _entries {
    checkInitialized();
    return _tables.entries;
  }
}
