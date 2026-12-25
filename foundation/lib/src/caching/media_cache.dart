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

import 'package:fiber_network_media/src/caching/media_cache_entries.dart';
import 'package:fiber_network_media/src/entry/media_entries.dart';

/// Opens the entries a cache of the app keeps, in the database of the app,
/// bringing the table up to date first.
///
/// The entries are those of the shared table, seen through
/// [MediaCacheEntries]: the cache finds, stores and evicts its own media,
/// and leaves the measures and the announcements to the services. The
/// media the services delete are heard through `mediaRemovals`.
///
/// ```dart
/// final entries = await openMediaCache();
/// final subscription = mediaRemovals.listen((removal) {
///   removal.urlsOf(MediaKind.image).forEach(forget);
/// });
/// ```
Future<MediaCacheEntries> openMediaCache() => MediaEntries.open();

/// Opens the entries of a cache in a database in memory, for a test: no
/// file and no key of the device is touched.
///
/// ```dart
/// final entries = await openMediaCacheInMemory();
/// ```
Future<MediaCacheEntries> openMediaCacheInMemory() => MediaEntries.inMemory();
