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

import 'package:fiber_app_network_media/src/storage/image_entry_extension.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:meta/meta.dart';

/// The image of one key in the cache: its entry, read only when it is an
/// image, and deleted with its files.
@internal
final class ImageEntryAtKey {
  final MediaCacheEntries _entries;
  final ImageStorage _storage;
  final MediaKey _key;

  /// The image of [_key] in [_entries] and [_storage].
  const ImageEntryAtKey({required this._entries, required this._storage, required this._key});

  /// The entry of the image, `null` when there is none, or when the entry
  /// of that URL is of another kind, kept by another package.
  MediaEntry? get() => switch (_entries.key(_key).get()) {
    final entry? when entry.isImage => entry,
    _ => null,
  };

  /// Deletes the entry of the image, then its files, when there is one.
  Future<void> delete() async {
    final entry = get();
    if (entry == null) return;
    _entries.key(entry.id).delete();
    await _storage.delete([entry.fileName]);
  }
}
