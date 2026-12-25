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

import 'package:fiber_network_media/src/entry/media_file_name.dart';
import 'package:fiber_network_media/src/kind/media_kind.dart';
import 'package:fiber_network_media/src/storage/media_storage_error_code.dart';
import 'package:fiber_network_media/src/storage/media_storage_exception.dart';
import 'package:fiber_network_media/src/storage/media_store.dart';
import 'package:path_provider/path_provider.dart';

/// Finds the folder the files go in, once, when they are prepared.
typedef MediaFolder = Future<Directory> Function();

/// The bytes of the media of one package, kept as files in one folder of
/// the device, named by their [MediaFileName].
///
/// Give each package a folder of its own, inside the cache folder of the
/// app, so that the system may empty it when it runs out of space and a
/// backup never counts it as data of the user. The files of every kind
/// work the same, a video of a gigabyte as well as an avatar: [write]
/// streams the bytes to the disk chunk by chunk and never holds the whole
/// file in memory, and [read] streams them back, a range at a time for a
/// player that seeks.
///
/// A file is written to its partial file first, then renamed, so a file
/// under its final name is always whole, and a download that stops keeps
/// its partial file to go on from it later. Two writes of one name run one
/// after the other, so the file holds the bytes of one of them; give one
/// folder to one [MediaFiles], which keeps that order.
///
/// ```dart
/// final files = MediaFiles(() async {
///   final cache = await getApplicationCacheDirectory();
///   return Directory('${cache.path}/videos');
/// });
/// await files.prepare();
/// final size = await files.write(fileName: name, bytes: response.stream);
/// ```
final class MediaFiles implements MediaStore {
  final MediaFolder _folder;
  final Map<String, Completer<void>> _writes = {};
  Directory? _directory;

  /// The files in the folder [_folder] finds.
  MediaFiles(this._folder);

  /// The files of the media of [kind], in the folder of that kind inside
  /// the cache folder of the app.
  ///
  /// The app that stores a kind and the services that clear it both open
  /// the same folder this way, so a file the app wrote is the file the
  /// services delete. The images keep `network_media_cache`, the name the
  /// folder had before the kinds, so that the images a device already
  /// keeps stay; every other kind gets `network_media_<kind>`, such as
  /// `network_media_video`.
  ///
  /// ```dart
  /// final images = MediaFiles.ofKind(MediaKind.image);
  /// await images.prepare();
  /// ```
  factory MediaFiles.ofKind(MediaKind kind) => MediaFiles(() async {
    final cache = await getApplicationCacheDirectory();
    return Directory('${cache.path}${Platform.pathSeparator}${folderOf(kind)}');
  });

  /// The name of the folder of the media of [kind] inside the cache folder
  /// of the app, such as `network_media_cache` for the images.
  static String folderOf(MediaKind kind) => switch (kind) {
    MediaKind.image => 'network_media_cache',
    _ => 'network_media_${kind.name}',
  };

  Directory get _prepared => _directory ?? (throw const MediaStorageException(code: MediaStorageErrorCode.notPrepared));

  /// Finds and creates the folder, once, before any other call.
  ///
  /// Throws a [MediaStorageException] of code `noFolder` when it cannot,
  /// and tries again on the next call.
  Future<void> prepare() async {
    if (_directory != null) return;
    try {
      _directory = await (await _folder()).create(recursive: true);
    } on Object catch (error, stackTrace) {
      throw MediaStorageException(code: MediaStorageErrorCode.noFolder, cause: error, causeStackTrace: stackTrace);
    }
  }

  /// The path of the file [fileName], whether or not it is there.
  String pathOf(MediaFileName fileName) => '${_prepared.path}${Platform.pathSeparator}${fileName.value}';

  /// The size of the file [fileName], in bytes, `null` when it is not
  /// there.
  Future<int?> sizeOf(MediaFileName fileName) => _lengthOf(_fileOf(fileName));

  /// The size of the partial file of [fileName], in bytes, `null` when
  /// there is none.
  Future<int?> partSizeOf(MediaFileName fileName) => _lengthOf(_fileOf(fileName.part));

  /// Writes [bytes] as [fileName], after the [offset] bytes already in its
  /// partial file (0 starts a new one), and answers the size of the whole
  /// file, as the disk holds it.
  ///
  /// The chunks go to the disk as they come, so a stream of any length
  /// fits. The file takes its name only once every byte arrived: until
  /// then, the bytes stay in the partial file. A write of a name already
  /// being written starts once the other one ends.
  ///
  /// Throws what [bytes] throws, and leaves the partial file for the
  /// caller to keep, for a resume, or to delete with [deletePart]. Throws
  /// a [MediaStorageException] of code `write` when the disk refuses a
  /// byte, after deleting the partial file.
  Future<int> write({required MediaFileName fileName, required Stream<List<int>> bytes, int offset = 0}) async {
    final previous = _writes[fileName.value];
    final turn = Completer<void>();
    _writes[fileName.value] = turn;
    try {
      await previous?.future;
      return await _write(fileName: fileName, bytes: bytes, offset: offset);
    } finally {
      if (identical(_writes[fileName.value], turn)) {
        _writes.remove(fileName.value);
      }
      turn.complete();
    }
  }

  Future<int> _write({required MediaFileName fileName, required Stream<List<int>> bytes, required int offset}) async {
    final part = _fileOf(fileName.part);
    final int byteSize;
    try {
      final file = await part.open(mode: offset > 0 ? FileMode.writeOnlyAppend : FileMode.writeOnly);
      try {
        await for (final chunk in bytes) {
          await file.writeFrom(chunk);
        }
        byteSize = await file.length();
      } finally {
        await file.close();
      }
      await part.rename(pathOf(fileName));
    } on FileSystemException catch (error, stackTrace) {
      await _deleteQuietly(part);
      throw MediaStorageException(
        code: MediaStorageErrorCode.write,
        fileName: fileName,
        cause: error,
        causeStackTrace: stackTrace,
      );
    }
    return byteSize;
  }

  /// The bytes of [fileName], from the byte [start] up to the byte [end]
  /// excluded, the whole file by default, a chunk at a time.
  ///
  /// A player that seeks reads the range it needs:
  ///
  /// ```dart
  /// files.read(name, start: 1 << 20, end: 2 << 20).listen(player.add);
  /// ```
  Stream<List<int>> read(MediaFileName fileName, {int? start, int? end}) => _fileOf(fileName).openRead(start, end);

  /// Deletes the partial file of [fileName], when there is one.
  Future<void> deletePart(MediaFileName fileName) => _deleteQuietly(_fileOf(fileName.part));

  @override
  Future<void> delete(List<MediaFileName> fileNames) async {
    await Future.wait([for (final name in fileNames) _deleteQuietly(_fileOf(name))]);
  }

  @override
  Future<List<MediaFileName>> fileNames() async {
    final names = <MediaFileName>[];
    try {
      await for (final entity in _prepared.list()) {
        if (entity is File) {
          names.add(MediaFileName(entity.uri.pathSegments.last));
        }
      }
    } on FileSystemException {
      return names;
    }
    return names;
  }

  /// The size of every file of the folder, partial files included, in
  /// bytes, as the disk counts it.
  Future<int> totalBytes() async {
    final sizes = await Future.wait([for (final name in await fileNames()) _lengthOf(_fileOf(name))]);
    return sizes.fold<int>(0, (total, size) => total + (size ?? 0));
  }

  File _fileOf(MediaFileName fileName) => File(pathOf(fileName));

  static Future<int?> _lengthOf(File file) async {
    try {
      return await file.length();
    } on FileSystemException {
      return null;
    }
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      await file.delete();
    } on FileSystemException {
      return;
    }
  }
}
