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

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fiber_app_network_media/src/download/image_http_client.dart';
import 'package:fiber_app_network_media/src/image/image_location.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_app_network_media/src/storage/stored_image.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:meta/meta.dart';

/// The storage of a browser, which keeps no byte: every image stays at its
/// URL, and the HTTP cache of the browser keeps it as long as the server
/// allows.
///
/// A web app has no file system, and the Cache Storage API, the one store
/// of responses all three engines share, needs a secure context and cannot
/// read a response the server did not open to CORS. The browser already
/// keeps what the server lets it keep, so the cache keeps only what it
/// learned about each image in the database: its blurhash, its size and
/// its time to live.
///
/// The bytes of a download are held until they are read once, by the
/// blurhash of the image, then dropped.
@internal
final class BrowserImageStorage implements ImageStorage {
  final ImageHttpClient _client;
  final Map<Uri, Uint8List> _justWritten = {};

  /// The storage of a browser, reading each image again with [_client].
  BrowserImageStorage(this._client);

  @override
  Future<void> prepare() async {}

  @override
  ImageLocation locate({required MediaFileName fileName, required Uri url}) => RemoteImage(url);

  @override
  Future<int?> sizeOf(ImageLocation location) async => 0;

  @override
  Future<StoredImage> write({
    required MediaFileName fileName,
    required Uri url,
    required Stream<List<int>> bytes,
    required int offset,
  }) async {
    final builder = BytesBuilder(copy: false);
    await bytes.forEach(builder.add);
    _justWritten[url] = builder.takeBytes();
    return StoredImage(location: RemoteImage(url), byteSize: 0);
  }

  @override
  Future<int?> partSizeOf(MediaFileName fileName) async => null;

  @override
  ImagePart part(MediaFileName fileName) => ImagePart(() async {});

  @override
  Future<ui.ImmutableBuffer> read(ImageLocation location) async {
    final url = switch (location) {
      RemoteImage(:final url) => url,
      LocalImageFile(:final path) => Uri.file(path),
    };
    final bytes = _justWritten.remove(url) ?? await _client.read(url);
    return ui.ImmutableBuffer.fromUint8List(bytes);
  }

  @override
  Future<void> delete(List<MediaFileName> fileNames) async {}

  @override
  Future<List<MediaFileName>> fileNames() async => const [];
}
