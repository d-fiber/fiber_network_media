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

import 'dart:io';

import 'package:fiber_app_network_media/src/cache/cache_environment.dart';
import 'package:fiber_app_network_media/src/cache/network_image_cache.dart';
import 'package:fiber_app_network_media/src/cache/network_image_cache_options.dart';
import 'package:fiber_app_network_media/src/image/background_blur_hash.dart';
import 'package:fiber_app_network_media/src/storage/file_image_storage.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Starts `NetworkImageCache.instance` for a test: the images are sent by
/// [client], kept in [folder], and described in a database in memory, or
/// in the shared database when a test already set one up.
///
/// The test disposes the cache with `NetworkImageCache.dispose`, in real
/// time, since it waits for the files and the downloads:
///
/// ```dart
/// setUp(() {
///   startNetworkImageCacheForTest(
///     client: MockClient((request) async => http.Response.bytes(png, 200)),
///     folder: Directory.systemTemp.createTempSync(),
///   );
/// });
/// tearDown(NetworkImageCache.dispose);
/// ```
@visibleForTesting
void startNetworkImageCacheForTest({
  required http.Client client,
  required Directory folder,
  NetworkImageCacheOptions options = const NetworkImageCacheOptions(),
}) => NetworkImageCache.startWith(
  options: options,
  environment: CacheEnvironment(
    client: client,
    isOwningClient: false,
    storage: (_) => FileImageStorage(() async => folder),
    encode: blurHashInBackground,
    entriesFactory: _entriesInMemory,
  ),
);

/// The entries of the images in a database in memory, or in the shared
/// database when a test already set one up.
Future<MediaCacheEntries> _entriesInMemory() async {
  final entries = MediaCacheEntries();
  await entries.initialize(isInMemory: true);
  return entries;
}
