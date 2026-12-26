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

import 'dart:math';

import 'package:clock/clock.dart';
import 'package:fiber_network_media/src/entry/media_cache_entries.dart';
import 'package:fiber_network_media/src/entry/media_entry.dart';
import 'package:fiber_network_media/src/entry/media_entry_selection.dart';
import 'package:fiber_network_media/src/entry/media_file_name.dart';
import 'package:fiber_network_media/src/entry/media_key.dart';
import 'package:fiber_network_media/src/kind/media_kind.dart';
import 'package:fiber_network_media/src/storage/media_store.dart';

/// Whether the medium [key] is in use, so that the eviction leaves its
/// entry, its file and its partial file alone: a download of it runs or is
/// paused, or a screen shows it.
typedef MediaInUse = bool Function(MediaKey key);

/// Deletes what a package no longer keeps: the expired media, the files no
/// entry holds, and the media used least recently once the files are over
/// their budget.
///
/// It decides what goes; the package decides when, as when it opens and
/// after each download. Give it a [kind] and it touches the media of that
/// kind only, so a video player with a budget of a gigabyte never evicts
/// the avatars of `network_image`. Without a kind, the budget and the
/// expiry cover every kind of the table, for an app that wants one budget
/// for all its media.
///
/// Each batch deletes at most [batchSize] entries, one statement each,
/// then deletes their files all at once, so the caller never waits long in
/// a row, and the entry always goes before its file, so that no entry ever
/// points to a file already deleted. A medium in use is never deleted: a
/// batch reads past the media in use it skips.
///
/// ```dart
/// final eviction = MediaEviction(
///   entries: entries,
///   files: files,
///   kind: MediaKind.video,
///   isInUse: player.isPlaying,
/// );
/// await eviction.purgeExpired();
/// await eviction.sweepOrphans();
/// await eviction.keepUnder(maxBytes: 1 << 30);
/// ```
final class MediaEviction {
  /// The entries deleted in one statement.
  static const int batchSize = 500;

  /// The entries of the media.
  final MediaCacheEntries entries;

  /// The files of the media, in the folder of the package.
  final MediaStore files;

  /// The kind evicted, every kind when it is `null`.
  final MediaKind? kind;

  /// Whether a medium is in use, and so kept.
  final MediaInUse isInUse;
  bool _isStopped = false;

  /// The eviction of the media of [kind] in [entries] and [files], sparing
  /// what [isInUse] tells.
  MediaEviction({required this.entries, required this.files, required this.isInUse, this.kind});

  /// Whether [stop] was called: a step that runs ends after its batch.
  bool get isStopped => _isStopped;

  /// Ends every step after the batch it runs, as when the package closes.
  void stop() => _isStopped = true;

  /// Deletes the expired media and their files, the oldest expiry first,
  /// batch after batch until none is left but those in use.
  ///
  /// The media in use stay, and the next batch reads past them, so that a
  /// list of shown media longer than a batch never hides the expired media
  /// after it.
  Future<void> purgeExpired() async {
    var kept = 0;
    while (!_isStopped) {
      final limit = kept + batchSize;
      final batch = _evicted.expired(now: clock.now(), limit: limit);
      final expired = [
        for (final entry in batch)
          if (!isInUse(entry.id)) entry,
      ];
      kept = batch.length - expired.length;
      if (expired.isEmpty && batch.length < limit) return;
      if (expired.isNotEmpty) await forget(expired);
    }
  }

  /// Deletes the files no entry holds: the partial files of the last
  /// launch, and what a crash left between a write and its entry.
  ///
  /// The folder is listed once, then each batch of names is checked
  /// against the entries and the media in use right before its files are
  /// deleted, in the same turn of the event loop, so that a download that
  /// renamed its file or saved its entry meanwhile keeps its file. The
  /// files of every kind are checked against the entries of every kind, so
  /// a folder shared by two kinds keeps both.
  Future<void> sweepOrphans() async {
    if (_isStopped) return;
    final names = await files.fileNames();
    for (var start = 0; start < names.length && !_isStopped; start += batchSize) {
      final end = min(start + batchSize, names.length);
      await files.delete(_orphansOf(names.sublist(start, end)));
    }
  }

  /// Keeps the files under [maxBytes], deleting the media used least
  /// recently first.
  ///
  /// The medium [spared], such as the one just given to its caller, stays
  /// even when it alone is larger than the budget, and so do the media in
  /// use: the next batch reads past them, so that a list of shown media
  /// longer than a batch never stops the eviction of the media after it.
  Future<void> keepUnder({required int maxBytes, MediaKey? spared}) async {
    var total = _evicted.totalBytes();
    var kept = 0;
    while (!_isStopped && total > maxBytes) {
      final limit = kept + batchSize;
      final batch = _evicted.oldestUsed(limit);
      final evicted = <MediaEntry>[];
      kept = 0;
      for (final entry in batch) {
        if (total <= maxBytes) break;
        if (entry.id == spared || isInUse(entry.id)) {
          kept++;
        } else {
          evicted.add(entry);
          total -= entry.byteSize;
        }
      }
      if (evicted.isEmpty && batch.length < limit) return;
      if (evicted.isNotEmpty) await forget(evicted);
    }
  }

  /// Deletes [forgotten], then their files.
  Future<void> forget(List<MediaEntry> forgotten) async {
    entries.keys(forgotten.map((entry) => entry.id).toList()).delete();
    await files.delete(forgotten.map((entry) => entry.fileName).toList());
  }

  /// The names of [batch] that no entry holds and whose medium is not in
  /// use now.
  List<MediaFileName> _orphansOf(List<MediaFileName> batch) {
    final held = {
      ...entries.keys([for (final name in batch) ?name.key]).fileNames(),
    };
    return [
      for (final name in batch)
        if (!held.contains(name) && !_isNameInUse(name)) name,
    ];
  }

  /// The entries of [kind], or every entry when it is `null`.
  MediaEntrySelection get _evicted => switch (kind) {
    final kind? => entries.kind(kind),
    null => entries.all,
  };

  bool _isNameInUse(MediaFileName name) {
    final key = name.key;
    return key != null && isInUse(key);
  }
}
