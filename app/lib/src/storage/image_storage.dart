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

import 'dart:ui' as ui;

import 'package:fiber_app_network_media/src/image/image_location.dart';
import 'package:fiber_app_network_media/src/storage/stored_image.dart';
import 'package:fiber_network_media/caching.dart';

/// Where the bytes of the cached images live: files in the cache folder of
/// the app, or nothing but the URL in a browser.
///
/// The cache reads and writes its images only through this interface, so
/// that the same code runs on a device and in a browser, and a test gives
/// a folder of its own. It is the [MediaStore] the eviction of
/// `fiber_network_media` lists and deletes the files of.
abstract interface class ImageStorage implements MediaStore {
  /// Finds the folder of the files, once, before any other call.
  ///
  /// Throws a `NetworkImageException` of code `storage` when there is
  /// none, as in a test without the plugin of `path_provider`.
  Future<void> prepare();

  /// Where the image of [url] kept as [fileName] is read from, whether or
  /// not it is there.
  ImageLocation locate({required MediaFileName fileName, required Uri url});

  /// The size of the image at [location], in bytes, `null` when it is not
  /// there anymore. A browser keeps no file, so it answers 0.
  Future<int?> sizeOf(ImageLocation location);

  /// Writes [bytes], the image of [url], as [fileName], after the [offset]
  /// bytes already in its partial file (0 to start a new one), replacing
  /// the image of that name only once every byte arrived, so that a failed
  /// download never leaves half a file under the name of a whole one.
  ///
  /// Throws what [bytes] throws, and leaves the partial file for the
  /// caller to keep or delete through [part]. Throws a
  /// `NetworkImageException` of code `storage` when the file cannot be
  /// written, as on a full disk, after deleting the partial file.
  Future<StoredImage> write({
    required MediaFileName fileName,
    required Uri url,
    required Stream<List<int>> bytes,
    required int offset,
  });

  /// The size of the partial file of [fileName], in bytes, `null` when
  /// there is none, as always in a browser.
  Future<int?> partSizeOf(MediaFileName fileName);

  /// The partial file of [fileName]: `part(fileName).delete()` deletes it,
  /// when there is one.
  ImagePart part(MediaFileName fileName);

  /// The bytes at [location], for the engine to decode.
  Future<ui.ImmutableBuffer> read(ImageLocation location);
}

/// The partial file of an image, as `ImageStorage.part` gives it.
final class ImagePart {
  final Future<void> Function() _delete;

  /// The partial file that [_delete] deletes.
  const ImagePart(this._delete);

  /// Deletes the partial file, when there is one.
  Future<void> delete() => _delete();
}
