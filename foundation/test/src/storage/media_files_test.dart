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
import 'package:flutter_test/flutter_test.dart';

/// [count] chunks of [chunkSize] bytes, each filled with its index, made
/// one at a time as a download would send them.
Stream<List<int>> _chunks({required int count, required int chunkSize}) async* {
  for (var index = 0; index < count; index++) {
    yield List<int>.filled(chunkSize, index % 256);
  }
}

/// [count] chunks of [value], each one after a pause, as a slow download
/// sends them while another runs.
Stream<List<int>> _slowChunks({required int value, required int count}) async* {
  for (var index = 0; index < count; index++) {
    await Future<void>.delayed(Duration.zero);
    yield List<int>.filled(16, value);
  }
}

/// [bytes], then a connection lost, as a download cut short.
Stream<List<int>> _cutAfter(List<int> bytes) async* {
  yield bytes;
  throw const SocketException('lost');
}

void main() {
  late Directory folder;
  late MediaFiles files;
  const name = MediaFileName('key.mp4');

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('network_media_');
    files = MediaFiles(() async => Directory('${folder.path}/videos'));
    await files.prepare();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('a large stream is written chunk by chunk under its final name', () async {
    // Arrange
    const chunkSize = 64 * 1024;
    const count = 256;

    // Act
    final size = await files.write(
      fileName: name,
      bytes: _chunks(count: count, chunkSize: chunkSize),
    );

    // Assert
    expect(size, count * chunkSize);
    expect(await files.sizeOf(name), count * chunkSize);
    expect(await files.partSizeOf(name), isNull);
    expect(await files.fileNames(), [name]);
  });

  test('a write goes on after the bytes of the partial file', () async {
    // Arrange
    final failing = _cutAfter([1, 2, 3]);
    await expectLater(files.write(fileName: name, bytes: failing), throwsA(isA<SocketException>()));
    final kept = await files.partSizeOf(name);

    // Act
    final size = await files.write(fileName: name, bytes: Stream<List<int>>.value([4, 5]), offset: kept!);

    // Assert
    expect(kept, 3);
    expect(size, 5);
    expect(await files.read(name).expand((chunk) => chunk).toList(), [1, 2, 3, 4, 5]);
  });

  test('two writes of one name at once leave the bytes of one of them, never a mix', () async {
    // Arrange
    const count = 32;

    // Act
    final sizes = await Future.wait([
      files.write(
        fileName: name,
        bytes: _slowChunks(value: 1, count: count),
      ),
      files.write(
        fileName: name,
        bytes: _slowChunks(value: 2, count: count),
      ),
    ]);

    // Assert
    final written = await files.read(name).expand((chunk) => chunk).toList();
    expect(sizes, [count * 16, count * 16]);
    expect(written, hasLength(count * 16));
    expect(written.toSet(), hasLength(1));
    expect(await files.partSizeOf(name), isNull);
  });

  test('a write that resumes from an offset with no partial file answers the size the disk holds', () async {
    // Act
    final size = await files.write(fileName: name, bytes: Stream<List<int>>.value([1, 2, 3]), offset: 100);

    // Assert
    expect(size, 3);
    expect(await files.sizeOf(name), 3);
  });

  test('a range of a file is read alone, as a player that seeks does', () async {
    // Arrange
    await files.write(fileName: name, bytes: Stream<List<int>>.value(List<int>.generate(10, (index) => index)));

    // Act
    final range = await files.read(name, start: 2, end: 5).expand((chunk) => chunk).toList();

    // Assert
    expect(range, [2, 3, 4]);
  });

  test('a write the disk refuses deletes its partial file and says so', () async {
    // Arrange
    folder.deleteSync(recursive: true);

    // Act
    final writing = files.write(fileName: name, bytes: Stream<List<int>>.value([1]));

    // Assert
    await expectLater(
      writing,
      throwsA(
        isA<MediaStorageException>()
            .having((error) => error.code, 'code', MediaStorageErrorCode.write)
            .having((error) => error.fileName, 'fileName', name),
      ),
    );
    folder.createSync();
  });

  test('the files are counted, then deleted, the missing ones skipped', () async {
    // Arrange
    const other = MediaFileName('other.mp3');
    await files.write(fileName: name, bytes: Stream<List<int>>.value([1, 2]));
    await files.write(fileName: other, bytes: Stream<List<int>>.value([3]));

    // Act
    final total = await files.totalBytes();
    await files.delete([name, const MediaFileName('missing.png')]);

    // Assert
    expect(total, 3);
    expect(await files.fileNames(), [other]);
  });

  test('the files cannot be used before they are prepared', () {
    // Arrange
    final unprepared = MediaFiles(() async => folder);

    // Act
    String path() => unprepared.pathOf(name);

    // Assert
    expect(
      path,
      throwsA(isA<MediaStorageException>().having((error) => error.code, 'code', MediaStorageErrorCode.notPrepared)),
    );
  });

  test('a folder that cannot be created is a noFolder error', () async {
    // Arrange
    final blocker = File('${folder.path}/blocker')..createSync();
    final blocked = MediaFiles(() async => Directory('${blocker.path}/inside'));

    // Act
    final preparing = blocked.prepare();

    // Assert
    await expectLater(
      preparing,
      throwsA(isA<MediaStorageException>().having((error) => error.code, 'code', MediaStorageErrorCode.noFolder)),
    );
  });

  test('the images keep the folder they had before the kinds', () {
    // Act
    final folder = MediaFiles.folderOf(MediaKind.image);

    // Assert
    expect(folder, 'network_media_cache');
  });

  test('every other kind gets a folder named after it', () {
    // Act
    final folders = [
      for (final kind in MediaKind.values)
        if (kind != MediaKind.image) MediaFiles.folderOf(kind),
    ];

    // Assert
    expect(folders, ['network_media_video', 'network_media_audio', 'network_media_document', 'network_media_other']);
  });
}
