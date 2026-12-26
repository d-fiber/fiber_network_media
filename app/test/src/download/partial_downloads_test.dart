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

import 'dart:async';
import 'dart:ui' as ui;

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/download/image_version.dart';
import 'package:fiber_app_network_media/src/download/partial_download.dart';
import 'package:fiber_app_network_media/src/download/partial_downloads.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_app_network_media/src/storage/stored_image.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

/// A storage whose partial files hold the 100 bytes of `_partial`, and
/// whose deletions of partial files wait for [releaseDeletion].
final class _GatedDeletions implements ImageStorage {
  static const int partSize = 100;
  final List<MediaFileName> deletedParts = [];
  final Completer<void> _deletion = Completer<void>();

  _GatedDeletions();

  void releaseDeletion() => _deletion.complete();

  @override
  ImagePart part(MediaFileName fileName) => ImagePart(() async {
    await _deletion.future;
    deletedParts.add(fileName);
  });

  @override
  Future<int?> partSizeOf(MediaFileName fileName) async => deletedParts.contains(fileName) ? null : partSize;

  @override
  Future<void> prepare() async {}

  @override
  ImageLocation locate({required MediaFileName fileName, required Uri url}) => RemoteImage(url);

  @override
  Future<int?> sizeOf(ImageLocation location) async => null;

  @override
  Future<StoredImage> write({
    required MediaFileName fileName,
    required Uri url,
    required Stream<List<int>> bytes,
    required int offset,
  }) => throw UnimplementedError();

  @override
  Future<ui.ImmutableBuffer> read(ImageLocation location) => throw UnimplementedError();

  @override
  Future<void> delete(List<MediaFileName> fileNames) async {}

  @override
  Future<List<MediaFileName>> fileNames() async => const [];
}

final MediaKey _key = MediaKey.of(Uri.parse('https://example.com/a.png'));

final PartialDownload _partial = PartialDownload(
  fileName: MediaFileName('${_key.value}.png'),
  receivedBytes: 100,
  totalBytes: 1000,
  version: const ImageVersion(etag: '"v1"'),
  contentType: 'image/png',
  blurHash: null,
);

void main() {
  test('the last claim released drops the bytes a stopping download kept, '
      'so the next download starts from the first byte', () async {
    // Arrange
    final storage = _GatedDeletions()..releaseDeletion();
    final partials = PartialDownloads(storage)..claim(_key);
    await partials.keepOrDelete(key: _key, partial: _partial);

    // Act
    await partials.release(key: _key, isTakenOver: false);
    final next = await partials.take(_key);

    // Assert
    expect(next, isNull);
    expect(storage.deletedParts, [_partial.fileName]);
  });

  test('the next download waits for the deletion of the partial file of '
      'its image before it looks for bytes to resume', () async {
    // Arrange
    final storage = _GatedDeletions();
    final partials = PartialDownloads(storage)..claim(_key);
    await partials.keepOrDelete(key: _key, partial: _partial);
    unawaited(partials.release(key: _key, isTakenOver: false));
    var isTaken = false;
    final taking = partials.take(_key).whenComplete(() => isTaken = true);
    await pumpEventQueue();
    final isTakenBeforeDeletion = isTaken;

    // Act
    storage.releaseDeletion();
    final next = await taking;

    // Assert
    expect(isTakenBeforeDeletion, isFalse);
    expect(next, isNull);
    expect(storage.deletedParts, [_partial.fileName]);
  });

  test('a claim still held keeps the bytes for its resume', () async {
    // Arrange
    final storage = _GatedDeletions()..releaseDeletion();
    final partials = PartialDownloads(storage)
      ..claim(_key)
      ..claim(_key);
    await partials.keepOrDelete(key: _key, partial: _partial);

    // Act
    await partials.release(key: _key, isTakenOver: false);
    final next = await partials.take(_key);

    // Assert
    expect(next, _partial);
    expect(storage.deletedParts, isEmpty);
  });

  test('the bytes a resuming download takes over stay when the last claim '
      'is released', () async {
    // Arrange
    final storage = _GatedDeletions()..releaseDeletion();
    final partials = PartialDownloads(storage)..claim(_key);
    await partials.keepOrDelete(key: _key, partial: _partial);

    // Act
    await partials.release(key: _key, isTakenOver: true);
    final next = await partials.take(_key);

    // Assert
    expect(next, _partial);
    expect(storage.deletedParts, isEmpty);
  });
}
