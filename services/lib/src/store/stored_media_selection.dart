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
import 'package:fiber_services_network_media/src/store/stored_media.dart';
import 'package:meta/meta.dart';

/// Deletes media with their files, then tells the app.
typedef MediaForget = Future<void> Function(List<MediaEntry> forgotten);

/// Several stored media, chosen by `all`, `kind(kind)`, `expired()` or
/// `olderThan(age: age)`: nothing runs until one of its operations is called.
///
/// [delete] removes the rows, then their files, then tells the app through
/// `announceMediaRemoval`, batch after batch, so a cache of thousands of
/// media never holds the database for long.
///
/// ```dart
/// store.kind(MediaKind.image).totalBytes();
/// await store.olderThan(age: const Duration(days: 30)).delete();
/// await store.all.delete();
/// ```
final class StoredMediaSelection {
  /// The media read and deleted in one batch.
  static const int batchSize = MediaEviction.batchSize;
  final MediaEntrySelection _entries;
  final MediaForget _forget;
  final bool _isExpiredOnly;
  final Duration? _unusedFor;

  /// The media of an entry selection, those that expired or those not
  /// used for a while when asked, deleted with their files.
  @internal
  const StoredMediaSelection({
    required this._entries,
    required this._forget,
    this._isExpiredOnly = false,
    this._unusedFor,
  });

  /// The selected media now: the oldest expiry first for `expired()`, the
  /// one used least recently first otherwise.
  List<StoredMedia> get() => _read(_entries.count()).map(StoredMedia.of).toList();

  /// How many media are selected.
  int count() => _isFiltered ? _read(_entries.count()).length : _entries.count();

  /// The bytes the files of the selected media take.
  int totalBytes() =>
      _isFiltered ? _read(_entries.count()).fold(0, (total, entry) => total + entry.byteSize) : _entries.totalBytes();

  /// Deletes the selected media with their files, then tells the app.
  Future<void> delete() async {
    for (var batch = _read(batchSize); batch.isNotEmpty; batch = _read(batchSize)) {
      await _forget(batch);
    }
  }

  bool get _isFiltered => _isExpiredOnly || _unusedFor != null;

  /// At most [limit] of the selected entries, in the order of [get].
  List<MediaEntry> _read(int limit) {
    if (_isExpiredOnly) return _entries.expired(now: clock.now(), limit: limit);
    final oldest = _entries.oldestUsed(limit);
    final unusedFor = _unusedFor;
    if (unusedFor == null) return oldest;
    final cutoff = clock.now().subtract(unusedFor);
    return oldest.takeWhile((entry) => entry.lastUsedAt.isBefore(cutoff)).toList();
  }
}

/// The stored medium of one URL: `store.url(url)`.
///
/// ```dart
/// store.url(url).get(); // the medium, or null
/// await store.url(url).delete();
/// ```
final class StoredMediaAtUrl {
  final MediaCacheEntries _entries;
  final Uri _url;
  final MediaForget _forget;

  /// The medium of a URL, deleted with its file.
  @internal
  const StoredMediaAtUrl({required this._entries, required this._url, required this._forget});

  /// The medium, `null` when it is not stored.
  StoredMedia? get() => switch (_entries.url(_url).get()) {
    final entry? => StoredMedia.of(entry),
    null => null,
  };

  /// Whether the medium is stored.
  bool exists() => _entries.url(_url).exists();

  /// Deletes the medium and its file, when it is stored, then tells the
  /// app.
  Future<void> delete() async {
    if (_entries.url(_url).get() case final entry?) {
      await _forget([entry]);
    }
  }
}
