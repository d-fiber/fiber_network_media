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

import 'package:fiber_app_network_media/src/download/image_http_client.dart';
import 'package:fiber_app_network_media/src/image/background_blur_hash.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_app_network_media/src/storage/system_image_storage.dart'
    if (dart.library.io) 'package:fiber_app_network_media/src/storage/system_image_storage_io.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';

/// Builds the entries of the cache and sets them up, a lease of the shared
/// database.
typedef ImageEntriesFactory = Future<MediaCacheEntries> Function();

/// Makes the storage of the cache, given the client that downloads its
/// images, which a browser uses to read an image again.
typedef ImageStorageFactory = ImageStorage Function(ImageHttpClient client);

/// What the cache runs on: the client of its downloads, its storage, the
/// encoder of the blurhashes, and its entries.
///
/// An app runs on [CacheEnvironment.system]; a test gives doubles, as
/// `startNetworkImageCacheForTest` does.
@internal
final class CacheEnvironment {
  /// The client the images are downloaded with.
  final http.Client client;

  /// Whether the cache closes [client] when it is disposed: a client given
  /// by a test belongs to the test.
  final bool isOwningClient;

  /// Makes where the bytes are kept.
  final ImageStorageFactory storage;

  /// Computes a blurhash away from the UI isolate.
  final BlurHashEncoder encode;

  /// Builds and sets up the entries of the images.
  final ImageEntriesFactory entriesFactory;

  /// The environment of these doubles.
  const CacheEnvironment({
    required this.client,
    required this.isOwningClient,
    required this.storage,
    required this.encode,
    required this.entriesFactory,
  });

  /// The environment of the system the app runs on: files in the cache
  /// folder of a device or nothing in a browser, a blurhash computed in a
  /// background isolate, and the entries of the shared encrypted database.
  factory CacheEnvironment.system() => CacheEnvironment(
    client: http.Client(),
    isOwningClient: true,
    storage: systemImageStorage,
    encode: blurHashInBackground,
    entriesFactory: _deviceEntries,
  );

  /// The entries of the images in the shared encrypted database, set up.
  static Future<MediaCacheEntries> _deviceEntries() async {
    final entries = MediaCacheEntries();
    await entries.initialize();
    return entries;
  }
}
