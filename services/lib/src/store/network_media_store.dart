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

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_services_network_media/src/files/device_files.dart'
    if (dart.library.io) 'package:fiber_services_network_media/src/files/device_files_io.dart';
import 'package:fiber_services_network_media/src/store/stored_media_selection.dart';
import 'package:meta/meta.dart';

/// The files of the media of one kind, as the store deletes them.
typedef KindFiles = MediaStore Function(MediaKind kind);

/// What the app keeps of the media it fetched from the network, as the
/// services see it: what is stored, the room it takes, and the deletions
/// on demand.
///
/// The app stores its images by itself, and keeps them under the budget
/// it was given while it stores them. The user still wants to see what
/// the app keeps on the device and to get the room back: a settings screen
/// shows the size of the cache and a button that clears it, a job deletes
/// what was not used for a month. Those belong to the services, and go
/// through here.
///
/// A read names its media with a selector (`all`, `kind(kind)`,
/// `url(url)`, `expired()`, `olderThan(age: age)`), then says what to do with
/// them. Every deletion removes the rows first, then their files, then
/// tells the app through `announceMediaRemoval`, so that it drops the
/// pictures it decoded and downloads them again when they are next shown.
/// A deletion runs batch after batch, so a cache of thousands of media
/// never holds the database for long. A download the app runs meanwhile
/// goes on, and stores its medium once done. In a browser, which keeps the
/// bytes in its own cache, the rows alone are deleted.
///
/// The store holds a lease of the shared database: build it and await
/// [initialize] when the services start, and [dispose] it when done.
///
/// ```dart
/// final store = NetworkMediaStore();
/// await store.initialize();
/// final images = store.kind(MediaKind.image).totalBytes();
/// await store.kind(MediaKind.image).delete();
/// await store.dispose();
/// ```
final class NetworkMediaStore {
  /// The entries read and deleted in one batch.
  static const int batchSize = MediaEviction.batchSize;
  final MediaEntries _entries = MediaEntries();
  final KindFiles _filesOf;

  /// The store of the folders the app writes the media to, which reads
  /// nothing until [initialize].
  NetworkMediaStore() : _filesOf = deviceFilesOf;

  /// The store whose files [files] gives for each kind, as a test builds
  /// it on a folder of its own.
  @visibleForTesting
  NetworkMediaStore.of(KindFiles files) : _filesOf = files;

  /// `false` until [initialize] completes, `false` again after [dispose].
  Observable<bool> get isInitialized => _entries.isInitialized;

  /// Sets the store up on the database of the app, bringing the table up
  /// to date first.
  ///
  /// A second call returns at once, two calls at the same time share one
  /// setup, and a call after [dispose] sets the store up again.
  /// [isInMemory] keeps the entries in a database in memory, for a test.
  ///
  /// ```dart
  /// final store = NetworkMediaStore();
  /// await store.initialize();
  /// ```
  Future<void> initialize({bool isInMemory = false}) => _entries.initialize(isInMemory: isInMemory);

  /// Every medium stored: `all.get()` lists them, the one used least
  /// recently first, `all.totalBytes()` measures them, `all.delete()`
  /// deletes them with their files.
  StoredMediaSelection get all => StoredMediaSelection(entries: _entries.all, forget: _forget);

  /// The media of [kind]: `kind(kind).get()`, `kind(kind).totalBytes()`,
  /// `kind(kind).delete()`.
  StoredMediaSelection kind(MediaKind kind) => StoredMediaSelection(entries: _entries.kind(kind), forget: _forget);

  /// The medium of [url]: `url(url).get()` reads it, `null` when it is not
  /// stored, and `url(url).delete()` deletes it with its file.
  StoredMediaAtUrl url(Uri url) => StoredMediaAtUrl(entries: _entries, url: url, forget: _forget);

  /// The media of [kind] that expired, of every kind when it is `null`,
  /// the oldest expiry first: `expired().delete()`.
  StoredMediaSelection expired({MediaKind? kind}) =>
      StoredMediaSelection(entries: _selected(kind), forget: _forget, isExpiredOnly: true);

  /// The media of [kind] not used for [age], of every kind when it is
  /// `null`, the one used least recently first: a job that runs once a week
  /// deletes what nobody looked at for a month.
  ///
  /// An [age] of zero selects every medium used before now.
  ///
  /// ```dart
  /// await store.olderThan(age: const Duration(days: 30)).delete();
  /// ```
  StoredMediaSelection olderThan({required Duration age, MediaKind? kind}) =>
      StoredMediaSelection(entries: _selected(kind), forget: _forget, unusedFor: age);

  /// How many media and bytes each kind holds, in the order of
  /// [MediaKind.values], the kinds without any medium left out.
  ///
  /// ```dart
  /// for (final usage in store.usage()) {
  ///   print('${usage.kind.name}: ${usage.count} files, ${usage.bytes} bytes');
  /// }
  /// ```
  List<MediaUsage> usage() => _entries.usage();

  /// Deletes the media of [kind] used least recently, of every kind when
  /// it is `null`, until their files take [maxBytes] or less.
  ///
  /// A [maxBytes] of zero or less deletes every medium of [kind].
  ///
  /// ```dart
  /// await store.keepUnder(maxBytes: 100000000, kind: MediaKind.image);
  /// ```
  Future<void> keepUnder({required int maxBytes, MediaKind? kind}) async {
    final selected = _selected(kind);
    var total = selected.totalBytes();
    while (total > maxBytes) {
      final evicted = <MediaEntry>[];
      for (final entry in selected.oldestUsed(batchSize)) {
        if (total <= maxBytes) break;
        evicted.add(entry);
        total -= entry.byteSize;
      }
      if (evicted.isEmpty) return;
      await _forget(evicted);
    }
  }

  /// Releases the lease of the database: every read throws a
  /// `NotInitializedError` after, until [initialize] is called again.
  Future<void> dispose() => _entries.dispose();

  MediaEntrySelection _selected(MediaKind? kind) => switch (kind) {
    final kind? => _entries.kind(kind),
    null => _entries.all,
  };

  /// Deletes [forgotten], then their files, kind by kind, then tells the
  /// app.
  Future<void> _forget(List<MediaEntry> forgotten) async {
    _entries.keys(forgotten.map((entry) => entry.id).toList()).delete();
    for (final kind in MediaKind.values) {
      final names = [
        for (final entry in forgotten)
          if (entry.kind == kind) entry.fileName,
      ];
      if (names.isNotEmpty) {
        await _filesOf(kind).delete(names);
      }
    }
    announceMediaRemoval(MediaRemoval(forgotten));
  }
}
