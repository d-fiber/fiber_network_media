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

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_network_media/files.dart';
import 'package:fiber_services_network_media/fiber_services_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

/// The time the media of the tests are stored at.
final DateTime start = DateTime.utc(2026, 11, 2, 10);

/// A store on a database in memory and a temporary folder per kind, with
/// the entries and the folders the test reads back.
final class StoreHarness {
  /// The store under test.
  final NetworkMediaStore store;

  /// The entries the store reads, as the app writes them.
  final MediaEntries entries;

  /// The folder of the files of each kind.
  final Directory folder;
  final Map<MediaKind, MediaFiles> _files;

  StoreHarness._({required this.store, required this.entries, required this.folder, required this._files});

  /// Sets a store up, released at the end of the test.
  static Future<StoreHarness> start() async {
    final entries = MediaEntries();
    await entries.initialize(isInMemory: true);
    final folder = Directory.systemTemp.createTempSync('network_media_');
    final files = <MediaKind, MediaFiles>{
      for (final kind in MediaKind.values) kind: MediaFiles(() async => Directory('${folder.path}/${kind.name}')),
    };
    for (final kindFiles in files.values) {
      await kindFiles.prepare();
    }
    final store = NetworkMediaStore.of((kind) => files[kind]!);
    await store.initialize(isInMemory: true);
    final harness = StoreHarness._(store: store, entries: entries, folder: folder, files: files);
    addTearDown(() async {
      await harness.store.dispose();
      await entries.dispose();
      folder.deleteSync(recursive: true);
    });
    return harness;
  }

  /// Stores [entry] and a file of its size, as the app does after a
  /// download.
  Future<MediaEntry> keep(MediaEntry entry) async {
    await _files[entry.kind]!.write(fileName: entry.fileName, bytes: Stream.value(List<int>.filled(entry.byteSize, 1)));
    entries.save(entry);
    return entry;
  }

  /// Whether the file of [entry] is still on the disk.
  Future<bool> hasFileOf(MediaEntry entry) async => await _files[entry.kind]!.sizeOf(entry.fileName) != null;
}

/// A medium of [kind] at [path] of `example.com`, [byteSize] bytes long,
/// last used [usedAfter] after [start] and expiring [expiresAfter] after
/// it.
MediaEntry mediaAt({
  required String path,
  MediaKind kind = MediaKind.image,
  int byteSize = 10,
  Duration usedAfter = Duration.zero,
  Duration expiresAfter = const Duration(days: 30),
}) {
  final url = Uri.parse('https://example.com/$path');
  final key = MediaKey.of(url);
  return MediaEntry(
    id: key,
    url: url.toString(),
    kind: kind,
    mimeType: kind == MediaKind.image ? 'image/png' : 'video/mp4',
    byteSize: byteSize,
    fileName: MediaFileName.of(key: key, url: url, mimeType: null, kind: kind),
    createdAt: start,
    lastUsedAt: start.add(usedAfter),
    expiresAt: start.add(expiresAfter),
  );
}
