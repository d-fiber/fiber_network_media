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

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fiber_app_network_media/src/cache/cache_upkeep.dart';
import 'package:fiber_app_network_media/src/cache/image_entry_at_key.dart';
import 'package:fiber_app_network_media/src/image/image_location.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:meta/meta.dart';

/// The cache once its table and its folder are set up: the entries and the
/// files of the images, read and written together, and the upkeep that
/// deletes what is no longer kept.
@internal
final class ReadyCache {
  /// The entries of the images.
  final MediaCacheEntries entries;

  /// The files of the images.
  final ImageStorage storage;

  /// The deletions in the background.
  final CacheUpkeep upkeep;
  final List<MediaKey> _usedSinceLastWrite = [];
  bool _isDisposed = false;

  /// The cache of [entries] and [storage], kept by [upkeep].
  ReadyCache({required this.entries, required this.storage, required this.upkeep});

  /// The image of [key]: `key(key).get()` reads its entry, `null` when
  /// there is none or when the entry of that URL is of another kind, kept
  /// by another package, and `key(key).delete()` deletes it with its files.
  ImageEntryAtKey key(MediaKey key) => ImageEntryAtKey(entries: entries, storage: storage, key: key);

  /// Whether [entry] stopped being fresh now.
  bool isExpired(MediaEntry entry) => entry.isExpiredAt(clock.now());

  /// Where the image of [entry] is read from, whether or not it is there.
  ImageLocation locationOf(MediaEntry entry) => storage.locate(fileName: entry.fileName, url: entry.uri);

  /// Where the image of [entry] is, or `null` when its file is not there
  /// anymore or its size is not the one stored, in which case the entry
  /// and its files are deleted, so that the image downloads again.
  Future<ImageLocation?> checkedLocationOf(MediaEntry entry) async {
    final location = locationOf(entry);
    if (await storage.sizeOf(location) == entry.byteSize) return location;
    await key(entry.id).delete();
    return null;
  }

  /// Marks the image [key] as used now. The last uses of a frame are
  /// written together, in one statement, once the frame is built.
  void markUsed(MediaKey key) {
    if (_usedSinceLastWrite.isEmpty) {
      scheduleMicrotask(_writeLastUses);
    }
    _usedSinceLastWrite.add(key);
  }

  /// Stops the upkeep after its batch, writes the last uses, and releases
  /// the lease of the table.
  Future<void> dispose() async {
    await upkeep.close();
    _writeLastUses();
    _isDisposed = true;
    await entries.dispose();
  }

  void _writeLastUses() {
    if (_usedSinceLastWrite.isEmpty) return;
    final keys = <MediaKey>[];
    for (final key in _usedSinceLastWrite) {
      if (!keys.contains(key)) keys.add(key);
    }
    _usedSinceLastWrite.clear();
    if (!_isDisposed) {
      entries.keys(keys).markUsed(clock.now().toUtc());
    }
  }
}
