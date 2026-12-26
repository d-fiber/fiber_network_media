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

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/testing.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'image_server.dart';
import 'root_zone_client.dart';

/// Runs the release of a harness, in real time for a widget test.
typedef ReleaseRunner = Future<void> Function(Future<void> Function() release);

/// A cache started on an [ImageServer] and a folder of its own, with a
/// lease of its entries held by the test, so that the rows outlive a
/// restart of the cache.
final class CacheHarness {
  /// The server of the images.
  final ImageServer server;

  /// The folder of the files.
  final Directory folder;

  /// The entries, as the test reads and writes them.
  final MediaEntries entries;

  /// The client the cache sends with.
  final http.Client client;

  CacheHarness._({required this.server, required this.folder, required this.entries, required this.client});

  /// Starts a server, a folder and the cache with [options], and releases
  /// them at the end of the test through [releaseWith].
  static Future<CacheHarness> start({
    NetworkImageCacheOptions options = const NetworkImageCacheOptions(),
    ReleaseRunner? releaseWith,
  }) async {
    final entries = MediaEntries();
    await entries.initialize(isInMemory: true);
    final harness = CacheHarness._(
      server: await ImageServer.start(),
      folder: Directory.systemTemp.createTempSync('network_image_'),
      entries: entries,
      client: RootZoneClient(),
    );
    addTearDown(() => releaseWith == null ? harness._release() : releaseWith(harness._release));
    startNetworkImageCacheForTest(client: harness.client, folder: harness.folder, options: options);
    return harness;
  }

  /// The cache started last.
  NetworkImageCache get cache => NetworkImageCache.instance;

  /// The names of the files in [folder].
  List<String> get fileNames => [
    for (final entity in folder.listSync())
      if (entity is File) entity.uri.pathSegments.last,
  ]..sort();

  /// Disposes the cache, then starts it again with [options], on the same
  /// rows and files.
  Future<void> restart({NetworkImageCacheOptions options = const NetworkImageCacheOptions()}) async {
    await NetworkImageCache.dispose();
    startNetworkImageCacheForTest(client: client, folder: folder, options: options);
  }

  Future<void> _release() async {
    await NetworkImageCache.dispose();
    await entries.dispose();
    client.close();
    await server.close();
    folder.deleteSync(recursive: true);
  }
}
