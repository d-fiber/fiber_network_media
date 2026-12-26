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
import 'package:fiber_network_media/src/entry/media_entries.dart';
import 'package:fiber_network_media/src/entry/media_entry.dart';
import 'package:fiber_network_media/src/entry/media_entry_selection.dart';
import 'package:fiber_network_media/src/entry/media_key.dart';
import 'package:fiber_network_media/src/kind/media_kind.dart';

/// The entries of the media as a cache of the app sees them: what it finds,
/// stores and marks as used, and what its own upkeep reads and deletes.
///
/// A cache keeps itself: it purges what expired, sweeps the files no entry
/// holds, and keeps its kind under its budget. It never measures what the
/// whole device keeps nor tells the app what was deleted: the services do,
/// through the full `MediaEntries`.
///
/// Build it, then await [initialize] once before any read or write: the
/// entries are those of the shared table, in the database of the app. The
/// media the services delete are heard through `mediaRemovals`.
///
/// ```dart
/// final entries = MediaCacheEntries();
/// await entries.initialize();
/// final entry = entries.url(url).get();
/// if (entry != null && !entry.isExpiredAt(DateTime.now())) {
///   entries.keys([entry.id]).markUsed(DateTime.now().toUtc());
/// }
/// await entries.dispose();
/// ```
abstract interface class MediaCacheEntries {
  /// The entries of a cache, which read nothing until [initialize].
  factory MediaCacheEntries() = MediaEntries;

  /// `false` until [initialize] completes, `false` again after [dispose].
  Observable<bool> get isInitialized;

  /// Sets the entries up, bringing the table up to date first, as when an
  /// app that kept images only gets the kinds.
  ///
  /// A second call returns at once, two calls at the same time share one
  /// setup, and a call after [dispose] sets the entries up again.
  /// [isInMemory] keeps them in a new database in memory, for a test: no
  /// file and no key of the device is touched.
  ///
  /// ```dart
  /// final entries = MediaCacheEntries();
  /// await entries.initialize(isInMemory: true);
  /// ```
  Future<void> initialize({bool isInMemory = false});

  /// Every entry: `all.get()`, `all.totalBytes()`, `all.delete()`, and
  /// `all.save(entries)` to write several at once.
  AllMediaEntries get all;

  /// The entry of [key]: `key(key).get()` reads it, `null` when there is
  /// none, and `key(key).delete()` deletes it.
  KeySelection<MediaEntry> key(MediaKey key);

  /// The entry of the medium of [url]: `url(url).get()` reads it, `null`
  /// when there is none.
  KeySelection<MediaEntry> url(Uri url);

  /// The entries of [keys], those not there passed over:
  /// `keys(keys).markUsed(now)`, `keys(keys).fileNames()`,
  /// `keys(keys).delete()`.
  MediaEntrySelection keys(List<MediaKey> keys);

  /// The entries of [kind]: `kind(kind).totalBytes()`,
  /// `kind(kind).oldestUsed(limit)`, `kind(kind).expired(now:, limit:)`,
  /// `kind(kind).delete()`.
  MediaEntrySelection kind(MediaKind kind);

  /// Writes [entry] over the entry of its key, or adds it.
  void save(MediaEntry entry);

  /// Releases the lease of the table: every read and write throws a
  /// `NotInitializedError` after, until [initialize] is called again.
  Future<void> dispose();
}
