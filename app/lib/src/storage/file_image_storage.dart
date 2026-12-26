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
import 'dart:ui' as ui;

import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/image_location.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_app_network_media/src/storage/stored_image.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:fiber_network_media/files.dart';
import 'package:meta/meta.dart';

/// The images kept as files in one folder, as on Android, iOS, macOS,
/// Windows and Linux, through the `MediaFiles` of `fiber_network_media`.
///
/// Every read and write is asynchronous, so the UI isolate never waits for
/// the disk. A download is written to its partial file, then renamed, so a
/// file under its final name is always whole; a paused download keeps its
/// partial file to go on from it. The errors of the files become
/// `NetworkImageException`s, so that a caller never sees another type.
@internal
final class FileImageStorage implements ImageStorage {
  final MediaFiles _files;

  /// The files in the folder [folder] finds.
  FileImageStorage(MediaFolder folder) : _files = MediaFiles(folder);

  /// The storage of [_files], such as the folder of the images of the app
  /// that `MediaFiles.ofKind` gives.
  FileImageStorage.of(this._files);

  @override
  Future<void> prepare() async {
    try {
      await _files.prepare();
    } on MediaStorageException catch (error, stackTrace) {
      throw NetworkImageException.noCacheFolder(
        cause: error.cause ?? error,
        causeStackTrace: error.causeStackTrace ?? stackTrace,
      );
    }
  }

  @override
  ImageLocation locate({required MediaFileName fileName, required Uri url}) => LocalImageFile(_pathOf(fileName));

  @override
  Future<int?> sizeOf(ImageLocation location) async => switch (location) {
    LocalImageFile(:final path) => await _files.sizeOf(MediaFileName(File(path).uri.pathSegments.last)),
    RemoteImage() => null,
  };

  @override
  Future<StoredImage> write({
    required MediaFileName fileName,
    required Uri url,
    required Stream<List<int>> bytes,
    required int offset,
  }) async {
    final int byteSize;
    try {
      byteSize = await _files.write(fileName: fileName, bytes: bytes, offset: offset);
    } on MediaStorageException catch (error, stackTrace) {
      if (error.code == MediaStorageErrorCode.notPrepared) {
        throw const NetworkImageException.notInitialized();
      }
      throw NetworkImageException.storage(
        url: url,
        cause: error.cause ?? error,
        causeStackTrace: error.causeStackTrace ?? stackTrace,
      );
    }
    return StoredImage(location: LocalImageFile(_pathOf(fileName)), byteSize: byteSize);
  }

  @override
  Future<int?> partSizeOf(MediaFileName fileName) => _files.partSizeOf(fileName);

  @override
  ImagePart part(MediaFileName fileName) => ImagePart(() => _files.deletePart(fileName));

  @override
  Future<ui.ImmutableBuffer> read(ImageLocation location) => switch (location) {
    LocalImageFile(:final path) => ui.ImmutableBuffer.fromFilePath(path),
    RemoteImage(:final url) => throw NetworkImageException.storage(
      url: url,
      cause: 'a file storage reads no URL',
      causeStackTrace: StackTrace.current,
    ),
  };

  @override
  Future<void> delete(List<MediaFileName> fileNames) => _files.delete(fileNames);

  @override
  Future<List<MediaFileName>> fileNames() async {
    try {
      return await _files.fileNames();
    } on MediaStorageException {
      throw const NetworkImageException.notInitialized();
    }
  }

  String _pathOf(MediaFileName fileName) {
    try {
      return _files.pathOf(fileName);
    } on MediaStorageException {
      throw const NetworkImageException.notInitialized();
    }
  }
}
