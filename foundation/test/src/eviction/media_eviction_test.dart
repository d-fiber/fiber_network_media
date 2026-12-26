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

import 'package:clock/clock.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_network_media/files.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';

void main() {
  late Directory folder;
  late MediaFiles files;
  late MediaEntries entries;
  final inUse = <MediaKey>[];

  /// Saves [stored] and writes a file of its size for each.
  Future<void> keep(List<MediaEntry> stored) async {
    entries.all.save(stored);
    for (final entry in stored) {
      await files.write(fileName: entry.fileName, bytes: Stream<List<int>>.value(List<int>.filled(entry.byteSize, 0)));
    }
  }

  MediaEviction evictionOf([MediaKind? kind]) =>
      MediaEviction(entries: entries, files: files, kind: kind, isInUse: inUse.contains);

  List<String> keptPaths() => entries.all.oldestUsed(100).map((entry) => entry.uri.path).toList();

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('network_media_');
    files = MediaFiles(() async => folder);
    await files.prepare();
    entries = MediaEntries();
    await entries.initialize(isInMemory: true);
    inUse.clear();
  });
  tearDown(() {
    entries.dispose();
    folder.deleteSync(recursive: true);
  });

  group('a budget of one kind', () {
    test('evicts the least recently used of its kind, and no other kind', () async {
      // Arrange
      await keep([
        entryOf(path: 'old.mp4', kind: MediaKind.video, byteSize: 50),
        entryOf(path: 'avatar.png', byteSize: 10),
        entryOf(path: 'new.mp4', kind: MediaKind.video, byteSize: 50, usedAfter: const Duration(hours: 1)),
      ]);

      // Act
      await evictionOf(MediaKind.video).keepUnder(maxBytes: 60);

      // Assert
      expect(keptPaths(), ['/avatar.png', '/new.mp4']);
      expect(await files.totalBytes(), 60);
    });

    test('keeps the medium spared, and those in use', () async {
      // Arrange
      final spared = entryOf(path: 'a.png', byteSize: 50);
      final held = entryOf(path: 'b.png', byteSize: 50, usedAfter: const Duration(hours: 1));
      await keep([spared, held, entryOf(path: 'c.png', byteSize: 50, usedAfter: const Duration(hours: 2))]);
      inUse.add(held.id);

      // Act
      await evictionOf(MediaKind.image).keepUnder(maxBytes: 10, spared: spared.id);

      // Assert
      expect(keptPaths(), ['/a.png', '/b.png']);
    });
  });

  test('a budget of every kind evicts across kinds, the least recently used '
      'first', () async {
    // Arrange
    await keep([
      entryOf(path: 'song.mp3', kind: MediaKind.audio, byteSize: 40),
      entryOf(path: 'clip.mp4', kind: MediaKind.video, byteSize: 40, usedAfter: const Duration(hours: 1)),
      entryOf(path: 'cover.png', byteSize: 40, usedAfter: const Duration(hours: 2)),
      entryOf(path: 'terms.pdf', kind: MediaKind.document, byteSize: 40, usedAfter: const Duration(hours: 3)),
    ]);

    // Act
    await evictionOf().keepUnder(maxBytes: 80);

    // Assert
    expect(keptPaths(), ['/cover.png', '/terms.pdf']);
    expect(entries.usage(), const [
      MediaUsage(kind: MediaKind.image, count: 1, bytes: 40),
      MediaUsage(kind: MediaKind.document, count: 1, bytes: 40),
    ]);
  });

  test('the purge of one kind deletes its expired media and their files '
      'only', () async {
    // Arrange
    await keep([
      entryOf(path: 'a.png', expiresAfter: const Duration(days: 1)),
      entryOf(path: 'b.mp4', kind: MediaKind.video, expiresAfter: const Duration(days: 1)),
      entryOf(path: 'c.png', expiresAfter: const Duration(days: 9)),
    ]);

    // Act
    await withClock(Clock.fixed(start.add(const Duration(days: 2))), evictionOf(MediaKind.image).purgeExpired);

    // Assert
    expect(keptPaths(), ['/b.mp4', '/c.png']);
    expect(await files.fileNames(), hasLength(2));
  });

  test('the sweep deletes the files no entry holds, and keeps the files of '
      'every kind that has one', () async {
    // Arrange
    final image = entryOf(path: 'a.png');
    final video = entryOf(path: 'b.mp4', kind: MediaKind.video);
    final downloading = entryOf(path: 'c.mp3', kind: MediaKind.audio);
    await keep([image, video]);
    await files.write(fileName: const MediaFileName('orphan.png'), bytes: Stream<List<int>>.value([1]));
    await files.write(fileName: downloading.fileName, bytes: Stream<List<int>>.value([1]));
    inUse.add(downloading.id);

    // Act
    await evictionOf(MediaKind.image).sweepOrphans();

    // Assert
    expect(await files.fileNames(), unorderedEquals([image.fileName, video.fileName, downloading.fileName]));
  });

  test('a stopped eviction deletes nothing more', () async {
    // Arrange
    await keep([entryOf(path: 'a.png', byteSize: 50)]);
    final eviction = evictionOf()..stop();

    // Act
    await eviction.keepUnder(maxBytes: 0);
    await eviction.sweepOrphans();

    // Assert
    expect(eviction.isStopped, isTrue);
    expect(entries.all.count(), 1);
  });

  group('past a first batch of media in use', () {
    test('the budget evicts the media after them', () async {
      // Arrange
      final stored = [
        for (var index = 0; index <= MediaEviction.batchSize; index++)
          entryOf(
            path: 'p$index.png',
            usedAfter: Duration(seconds: index),
          ),
      ];
      entries.all.save(stored);
      inUse.addAll(stored.take(MediaEviction.batchSize).map((entry) => entry.id).toList());

      // Act
      await evictionOf().keepUnder(maxBytes: MediaEviction.batchSize);

      // Assert
      expect(entries.all.totalBytes(), MediaEviction.batchSize);
      expect(entries.key(stored.last.id).get(), isNull);
    });

    test('the purge deletes the expired media after them', () async {
      // Arrange
      final stored = [
        for (var index = 0; index <= MediaEviction.batchSize; index++)
          entryOf(
            path: 'e$index.png',
            expiresAfter: Duration(seconds: index),
          ),
      ];
      entries.all.save(stored);
      inUse.addAll(stored.take(MediaEviction.batchSize).map((entry) => entry.id).toList());

      // Act
      await withClock(Clock.fixed(start.add(const Duration(days: 1))), evictionOf().purgeExpired);

      // Assert
      expect(entries.key(stored.last.id).get(), isNull);
      expect(entries.all.count(), MediaEviction.batchSize);
    });

    test('the budget ends when every medium is in use', () async {
      // Arrange
      final stored = [for (var index = 0; index < 3; index++) entryOf(path: 'h$index.png', byteSize: 10)];
      entries.all.save(stored);
      inUse.addAll(stored.map((entry) => entry.id).toList());

      // Act
      await evictionOf().keepUnder(maxBytes: 0).timeout(const Duration(seconds: 5));

      // Assert
      expect(entries.all.count(), 3);
    });
  });
}
