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

import 'package:fiber_network_media/src/entry/media_entry.dart';
import 'package:fiber_network_media/src/entry/media_file_name.dart';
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
/// ```dart
/// final entries = await MediaCache.open();
/// final entry = entries.findByUrl(url);
/// if (entry != null && !entry.isExpiredAt(DateTime.now())) {
///   entries.markUsed(keys: [entry.id], at: DateTime.now().toUtc());
/// }
/// entries.close();
/// ```
abstract interface class MediaCacheEntries {
  /// The entry of [key], `null` when there is none.
  MediaEntry? find(MediaKey key);

  /// The entry of the medium of [url], `null` when there is none.
  MediaEntry? findByUrl(Uri url);

  /// Writes [entry] over the entry of its key, or adds it.
  void save(MediaEntry entry);

  /// Deletes the entries of [keys], skipping the ones not there.
  void delete(List<MediaKey> keys);

  /// Deletes every entry of [kind], or every entry when [kind] is `null`.
  ///
  /// The files stay: delete them through your storage.
  void clear({MediaKind? kind});

  /// Sets the last use of the entries of [keys] to [at], in one statement.
  void markUsed({required List<MediaKey> keys, required DateTime at});

  /// At most [limit] entries of [kind] that expired before [now], the
  /// oldest expiry first; every kind when [kind] is `null`.
  List<MediaEntry> expired({required DateTime now, required int limit, MediaKind? kind});

  /// At most [limit] entries of [kind], the one used least recently first;
  /// every kind when [kind] is `null`.
  List<MediaEntry> leastRecentlyUsed({required int limit, MediaKind? kind});

  /// The size of the files of [kind], in bytes, of every kind when it is
  /// `null`: what a budget is checked against.
  int totalBytes({MediaKind? kind});

  /// The names of the files the entries of [kind] hold, of every kind when
  /// it is `null`.
  List<MediaFileName> fileNames({MediaKind? kind});

  /// The names of the files the entries of [keys] hold, read through the
  /// index of the key.
  List<MediaFileName> fileNamesOf(List<MediaKey> keys);

  /// Releases the lease of the table: no call is allowed after.
  void close();
}
