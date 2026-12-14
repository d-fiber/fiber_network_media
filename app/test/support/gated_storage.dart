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
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/storage/file_image_storage.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_app_network_media/src/storage/stored_image.dart';
import 'package:fiber_network_media/fiber_network_media.dart';

/// The files of a folder, whose listing and whose end of a download wait
/// for the test, so that the sweep of the files no entry holds runs at the
/// very moment the test chooses.
///
/// The listing of the files waits for [releaseListing]. A download renames
/// its partial file, completes [renamed], then waits for [releaseSaving]
/// before the cache saves its entry.
final class GatedStorage implements ImageStorage {
  final FileImageStorage _files;
  final Completer<void> _listing = Completer<void>();
  final Completer<List<MediaFileName>> _listed = Completer<List<MediaFileName>>();
  final Completer<MediaFileName> _renamed = Completer<MediaFileName>();
  final Completer<void> _saving = Completer<void>();

  /// Every name given to [delete], the first first.
  final List<MediaFileName> deleted = [];

  /// The files of [folder].
  GatedStorage(Directory folder) : _files = FileImageStorage(() async => folder);

  /// Completes with the name of the image a download renamed, before its
  /// entry is saved.
  Future<MediaFileName> get renamed => _renamed.future;

  /// Completes with the names the first listing found.
  Future<List<MediaFileName>> get listed => _listed.future;

  /// Lets the listing of the files go on.
  void releaseListing() => _listing.complete();

  /// Lets the download go on to save its entry.
  void releaseSaving() => _saving.complete();

  @override
  Future<void> prepare() => _files.prepare();

  @override
  ImageLocation locate({required MediaFileName fileName, required Uri url}) =>
      _files.locate(fileName: fileName, url: url);

  @override
  Future<int?> sizeOf(ImageLocation location) => _files.sizeOf(location);

  @override
  Future<StoredImage> write({
    required MediaFileName fileName,
    required Uri url,
    required Stream<List<int>> bytes,
    required int offset,
  }) async {
    final stored = await _files.write(fileName: fileName, url: url, bytes: bytes, offset: offset);
    _renamed.complete(fileName);
    await _saving.future;
    return stored;
  }

  @override
  Future<int?> partSizeOf(MediaFileName fileName) => _files.partSizeOf(fileName);

  @override
  Future<void> deletePart(MediaFileName fileName) => _files.deletePart(fileName);

  @override
  Future<ui.ImmutableBuffer> read(ImageLocation location) => _files.read(location);

  @override
  Future<void> delete(List<MediaFileName> fileNames) {
    deleted.addAll(fileNames);
    return _files.delete(fileNames);
  }

  @override
  Future<List<MediaFileName>> fileNames() async {
    await _listing.future;
    final names = await _files.fileNames();
    if (!_listed.isCompleted) {
      _listed.complete(names);
    }
    return names;
  }
}
