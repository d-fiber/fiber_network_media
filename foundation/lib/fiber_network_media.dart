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

/// The stored side of the media an app fetches from the network: images,
/// videos, sounds, documents, and anything else.
///
/// One table of the shared encrypted database describes every medium kept
/// on the device: its kind, its type, its file, its size, the version the
/// server gave it, how long it stays, and the facts of its kind. The app
/// side, `fiber_app_network_media`, keeps its images here; the services
/// side, `fiber_services_network_media`, lists, counts and deletes them.
/// The files live in `MediaFiles` of
/// `package:fiber_network_media/files.dart`, and
/// `announceMediaRemoval` tells the app what the services deleted.
///
/// This library is the one of the services. The image cache of the app
/// imports `package:fiber_network_media/caching.dart`, which
/// finds, stores and evicts its own media and leaves out what the services
/// own: `MediaEntries`, `MediaUsage` and `announceMediaRemoval`.
///
/// ```dart
/// final entries = MediaEntries();
/// await entries.initialize();
/// final entry = entries.url(url).get();
/// entries.usage(); // [MediaUsage(image: 120, 4812345 bytes), ...]
/// ```
library;

export 'package:fiber_network_media/gen/database/tables.g.dart' show MediaEntryCopyExtension;
export 'package:fiber_network_media/src/changes/media_removal.dart';
export 'package:fiber_network_media/src/changes/network_media_changes.dart';
export 'package:fiber_network_media/src/entry/media_cache_entries.dart';
export 'package:fiber_network_media/src/entry/media_entries.dart';
export 'package:fiber_network_media/src/entry/media_entry.dart';
export 'package:fiber_network_media/src/entry/media_entry_selection.dart';
export 'package:fiber_network_media/src/entry/media_extras.dart';
export 'package:fiber_network_media/src/entry/media_file_name.dart';
export 'package:fiber_network_media/src/entry/media_key.dart';
export 'package:fiber_network_media/src/entry/media_usage.dart';
export 'package:fiber_network_media/src/eviction/media_eviction.dart';
export 'package:fiber_network_media/src/kind/media_kind.dart';
export 'package:fiber_network_media/src/storage/media_storage_error_code.dart';
export 'package:fiber_network_media/src/storage/media_storage_exception.dart';
export 'package:fiber_network_media/src/storage/media_store.dart';
export 'package:fiber_observable/fiber_observable.dart' show NotInitializedError, Observable;
