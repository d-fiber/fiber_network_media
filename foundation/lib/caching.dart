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

/// What a cache of the app may use of the media: find, store and mark its
/// media as used, and keep itself, with the purge of the expired media, the
/// sweep of the files no entry holds and the eviction under a budget.
///
/// A cache is the one exception to the app that only writes: it reads,
/// updates and deletes its own entries, because they are the housekeeping
/// of a cache, not data the services own. What belongs to the services
/// stays out: `MediaEntries` with its `usage`, `MediaUsage`,
/// and `announceMediaRemoval`, through which they tell the app what
/// they deleted. The files of a device are in
/// `package:fiber_network_media/files.dart`, which uses
/// `dart:io`.
///
/// ```dart
/// import 'package:fiber_network_media/caching.dart';
///
/// final entries = MediaCacheEntries();
/// await entries.initialize();
/// final eviction = MediaEviction(
///   entries: entries,
///   files: files,
///   kind: MediaKind.image,
///   isInUse: (key) => key == shown,
/// );
/// await eviction.keepUnder(maxBytes: 500000000);
/// ```
library;

export 'package:fiber_network_media/gen/database/tables.g.dart' show MediaEntryCopyExtension;
export 'package:fiber_network_media/src/changes/media_removal.dart';
export 'package:fiber_network_media/src/changes/network_media_changes.dart' show mediaRemovals;
export 'package:fiber_network_media/src/entry/media_cache_entries.dart';
export 'package:fiber_network_media/src/entry/media_entry.dart';
export 'package:fiber_network_media/src/entry/media_entry_selection.dart';
export 'package:fiber_network_media/src/entry/media_extras.dart';
export 'package:fiber_network_media/src/entry/media_file_name.dart';
export 'package:fiber_network_media/src/entry/media_key.dart';
export 'package:fiber_network_media/src/eviction/media_eviction.dart';
export 'package:fiber_network_media/src/kind/media_kind.dart';
export 'package:fiber_network_media/src/storage/media_storage_error_code.dart';
export 'package:fiber_network_media/src/storage/media_storage_exception.dart';
export 'package:fiber_network_media/src/storage/media_store.dart';
export 'package:fiber_observable/fiber_observable.dart' show NotInitializedError, Observable;
