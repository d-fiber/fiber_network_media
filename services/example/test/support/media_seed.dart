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

final class MediaSeed {
  final DateTime now;
  final MediaEntries _entries = MediaEntries();
  final Directory _folder = Directory.systemTemp.createTempSync('network_media_');
  late final Map<MediaKind, MediaFiles> _files = {
    for (final kind in MediaKind.values) kind: MediaFiles(() async => Directory('${_folder.path}/${kind.name}')),
  };
  late final NetworkMediaStore store = NetworkMediaStore.of((kind) => _files[kind] ?? MediaFiles.ofKind(kind));

  MediaSeed(this.now);

  Observable<bool> get isInitialized => store.isInitialized;

  Future<void> initialize() async {
    await _entries.initialize(isInMemory: true);
    for (final kindFiles in _files.values) {
      await kindFiles.prepare();
    }
    await store.initialize(isInMemory: true);
  }

  Future<Uri> keep({
    required String path,
    required MediaKind kind,
    required int byteSize,
    Duration shownAgo = Duration.zero,
    Duration expiresIn = const Duration(days: 7),
  }) async {
    final url = Uri.parse('https://example.com/$path');
    final key = MediaKey.of(url);
    final fileName = MediaFileName.of(key: key, url: url, mimeType: null, kind: kind);
    await _files[kind]?.write(fileName: fileName, bytes: Stream.value(List<int>.filled(byteSize, 1)));
    _entries.save(
      MediaEntry(
        id: key,
        url: url.toString(),
        kind: kind,
        byteSize: byteSize,
        fileName: fileName,
        createdAt: now.subtract(shownAgo),
        lastUsedAt: now.subtract(shownAgo),
        expiresAt: now.add(expiresIn),
      ),
    );
    return url;
  }

  Future<bool> hasFile({required Uri url, required MediaKind kind}) async {
    final fileName = MediaFileName.of(key: MediaKey.of(url), url: url, mimeType: null, kind: kind);
    return await _files[kind]?.sizeOf(fileName) != null;
  }

  Future<void> dispose() async {
    await store.dispose();
    await _entries.dispose();
    _folder.deleteSync(recursive: true);
  }
}
