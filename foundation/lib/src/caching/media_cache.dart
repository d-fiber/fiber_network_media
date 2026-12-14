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
import 'package:fiber_network_media/src/changes/media_removal.dart';
import 'package:fiber_network_media/src/changes/network_media_changes.dart';
import 'package:fiber_network_media/src/entry/media_entries.dart';

/// Where a cache of the app opens its entries and hears what the services
/// deleted.
///
/// The entries it opens are those of the shared table, seen through
/// [MediaCacheEntries]: the cache finds, stores and evicts its own media,
/// and leaves the measures and the announcements to the services.
///
/// ```dart
/// final entries = await MediaCache.open();
/// final subscription = MediaCache.removals.listen((removal) {
///   removal.urlsOf(MediaKind.image).forEach(forget);
/// });
/// ```
// ignore: avoid_classes_with_only_static_members
abstract final class MediaCache {
  /// Opens the entries in the database of the app, bringing the table up
  /// to date first.
  static Future<MediaCacheEntries> open() => MediaEntries.open();

  /// Opens the entries in a database in memory, for a test: no file and no
  /// key of the device is touched.
  static Future<MediaCacheEntries> inMemory() => MediaEntries.inMemory();

  /// The media the services deleted, each removal once its entries and its
  /// files are gone, heard before the services tell the user.
  static Stream<MediaRemoval> get removals => NetworkMediaChanges.removals;
}
