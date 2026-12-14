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

import 'package:clock/clock.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_services_network_media/src/files/device_files.dart'
    if (dart.library.io) 'package:fiber_services_network_media/src/files/device_files_io.dart';
import 'package:fiber_services_network_media/src/store/stored_media.dart';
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
/// Every deletion removes the rows first, then their files, then tells the
/// app through `NetworkMediaChanges`, so that it drops the pictures it
/// decoded and downloads them again when they are next shown. A deletion
/// runs batch after batch, so a cache of thousands of media never holds
/// the database for long. A download the app runs meanwhile goes on, and
/// stores its medium once done. In a browser, which keeps the bytes in its
/// own cache, the rows alone are deleted.
///
/// The store holds a lease of the shared database: open it when the
/// services start, and close it when done.
///
/// ```dart
/// final store = await NetworkMediaStore.open();
/// final images = store.totalBytes(kind: MediaKind.image);
/// await store.clear(kind: MediaKind.image);
/// store.close();
/// ```
final class NetworkMediaStore {
  /// The entries read and deleted in one batch.
  static const int batchSize = MediaEviction.batchSize;

  final MediaEntries _entries;
  final KindFiles _filesOf;

  /// The store of [_entries], whose files [files] gives for each kind, as a
  /// test opens it on a database in memory and a folder of its own.
  @visibleForTesting
  NetworkMediaStore.of({required this._entries, required KindFiles files}) : _filesOf = files;

  /// Opens the store on the database of the app and the folders the app
  /// writes the media to.
  static Future<NetworkMediaStore> open() async =>
      NetworkMediaStore.of(entries: await MediaEntries.open(), files: deviceFilesOf);

  /// Every medium of [kind] stored, of every kind when it is `null`, the
  /// one used least recently first.
  List<StoredMedia> entries({MediaKind? kind}) => [
    for (final entry in _entries.leastRecentlyUsed(
      limit: _entries.count(kind: kind),
      kind: kind,
    ))
      StoredMedia.of(entry),
  ];

  /// How many media and bytes each kind holds, in the order of
  /// [MediaKind.values], the kinds without any medium left out.
  ///
  /// ```dart
  /// for (final usage in store.usage()) {
  ///   print('${usage.kind.name}: ${usage.count} files, ${usage.bytes} bytes');
  /// }
  /// ```
  List<MediaUsage> usage() => _entries.usage();

  /// The bytes the files of [kind] take, of every kind when it is `null`.
  int totalBytes({MediaKind? kind}) => _entries.totalBytes(kind: kind);

  /// Deletes every medium of [kind], of every kind when it is `null`, with
  /// its file.
  Future<void> clear({MediaKind? kind}) =>
      _deleteBatches(() => _entries.leastRecentlyUsed(limit: batchSize, kind: kind));

  /// Deletes the medium of [url] and its file, when it is stored.
  Future<void> remove(Uri url) async {
    if (_entries.findByUrl(url) case final entry?) {
      await _forget([entry]);
    }
  }

  /// Deletes the media of [kind] that expired, of every kind when it is
  /// `null`, the oldest expiry first.
  Future<void> pruneExpired({MediaKind? kind}) =>
      _deleteBatches(() => _entries.expired(now: clock.now(), limit: batchSize, kind: kind));

  /// Deletes the media of [kind] not used for [age], of every kind when it
  /// is `null`: a job that runs once a week deletes what nobody looked at
  /// for a month.
  ///
  /// An [age] of zero deletes every medium used before now.
  ///
  /// ```dart
  /// await store.pruneOlderThan(const Duration(days: 30));
  /// ```
  Future<void> pruneOlderThan(Duration age, {MediaKind? kind}) {
    final cutoff = clock.now().subtract(age);
    return _deleteBatches(
      () => _entries
          .leastRecentlyUsed(limit: batchSize, kind: kind)
          .takeWhile((entry) => entry.lastUsedAt.isBefore(cutoff))
          .toList(),
    );
  }

  /// Deletes the media of [kind] used least recently, of every kind when
  /// it is `null`, until their files take [maxBytes] or less.
  ///
  /// A [maxBytes] of zero or less deletes every medium of [kind].
  ///
  /// ```dart
  /// await store.keepUnder(maxBytes: 100000000, kind: MediaKind.image);
  /// ```
  Future<void> keepUnder({required int maxBytes, MediaKind? kind}) async {
    var total = _entries.totalBytes(kind: kind);
    while (total > maxBytes) {
      final evicted = <MediaEntry>[];
      for (final entry in _entries.leastRecentlyUsed(limit: batchSize, kind: kind)) {
        if (total <= maxBytes) break;
        evicted.add(entry);
        total -= entry.byteSize;
      }
      if (evicted.isEmpty) return;
      await _forget(evicted);
    }
  }

  /// Releases the lease of the database: no call is allowed after.
  void close() => _entries.close();

  /// Deletes the batches [next] reads, until it reads none.
  Future<void> _deleteBatches(List<MediaEntry> Function() next) async {
    for (var batch = next(); batch.isNotEmpty; batch = next()) {
      await _forget(batch);
    }
  }

  /// Deletes [forgotten], then their files, kind by kind, then tells the
  /// app.
  Future<void> _forget(List<MediaEntry> forgotten) async {
    _entries.delete([for (final entry in forgotten) entry.id]);
    for (final kind in MediaKind.values) {
      final names = [
        for (final entry in forgotten)
          if (entry.kind == kind) entry.fileName,
      ];
      if (names.isNotEmpty) {
        await _filesOf(kind).delete(names);
      }
    }
    NetworkMediaChanges.announce(MediaRemoval(forgotten));
  }
}
