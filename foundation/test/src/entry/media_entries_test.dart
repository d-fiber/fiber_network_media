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

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';

void main() {
  late MediaEntries entries;

  setUp(() async => entries = await MediaEntries.inMemory());
  tearDown(() => entries.close());

  group('each kind keeps its own facts', () {
    test('an image keeps its size and its blurhash', () {
      // Arrange
      final image = entryOf(path: 'cover.png').copyWith(
        mimeType: () => 'image/png',
        width: () => 640,
        height: () => 480,
        blurHash: () => 'LEHV6nWB2yk8pyo0adR*.7kCMdnj',
      );

      // Act
      entries.save(image);
      final read = entries.findByUrl(Uri.parse('https://example.com/cover.png'));

      // Assert
      expect(read?.kind, MediaKind.image);
      expect(read?.mimeType, 'image/png');
      expect(read?.width, 640);
      expect(read?.height, 480);
      expect(read?.blurHash, 'LEHV6nWB2yk8pyo0adR*.7kCMdnj');
      expect(read?.duration, isNull);
    });

    test('a video keeps its frame size, its duration and its bit rate', () {
      // Arrange
      final video = entryOf(path: 'clip.mp4', kind: MediaKind.video).copyWith(
        mimeType: () => 'video/mp4',
        width: () => 1920,
        height: () => 1080,
        duration: () => const Duration(minutes: 2, seconds: 5),
        bitRate: () => 4000000,
        extras: () => const MediaExtras([MediaExtra(name: 'codec', value: 'avc1')]),
      );

      // Act
      entries.save(video);
      final read = entries.find(video.id);

      // Assert
      expect(read?.kind, MediaKind.video);
      expect(read?.width, 1920);
      expect(read?.height, 1080);
      expect(read?.duration, const Duration(minutes: 2, seconds: 5));
      expect(read?.bitRate, 4000000);
      expect(read?.extras?.valueOf('codec'), 'avc1');
    });

    test('a sound keeps its duration, its channels and its sample rate', () {
      // Arrange
      final audio = entryOf(path: 'song.mp3', kind: MediaKind.audio).copyWith(
        mimeType: () => 'audio/mpeg',
        duration: () => const Duration(minutes: 3, seconds: 12),
        bitRate: () => 320000,
        channelCount: () => 2,
        sampleRate: () => 44100,
      );

      // Act
      entries.save(audio);
      final read = entries.find(audio.id);

      // Assert
      expect(read?.kind, MediaKind.audio);
      expect(read?.duration, const Duration(minutes: 3, seconds: 12));
      expect(read?.bitRate, 320000);
      expect(read?.channelCount, 2);
      expect(read?.sampleRate, 44100);
      expect(read?.width, isNull);
    });

    test('a document keeps what no column holds in its extras', () {
      // Arrange
      final document = entryOf(path: 'terms.pdf', kind: MediaKind.document).copyWith(
        mimeType: () => 'application/pdf',
        extras: () => const MediaExtras([MediaExtra(name: 'pages', value: '12')]),
      );

      // Act
      entries.save(document);
      final read = entries.find(document.id);

      // Assert
      expect(read?.kind, MediaKind.document);
      expect(read?.extras?.integerOf('pages'), 12);
    });

    test('any other medium keeps its type and its size alone', () {
      // Arrange
      final other = entryOf(
        path: 'data.bin',
        kind: MediaKind.other,
        byteSize: 42,
      ).copyWith(mimeType: () => 'application/octet-stream');

      // Act
      entries.save(other);
      final read = entries.find(other.id);

      // Assert
      expect(read?.kind, MediaKind.other);
      expect(read?.byteSize, 42);
      expect(read?.extras, isNull);
    });
  });

  test('the counts and the sizes are read per kind, and for all', () {
    // Arrange
    entries.saveAll([
      entryOf(path: 'a.png', byteSize: 10),
      entryOf(path: 'b.png', byteSize: 20),
      entryOf(path: 'c.mp4', kind: MediaKind.video, byteSize: 1000),
      entryOf(path: 'd.mp3', kind: MediaKind.audio, byteSize: 300),
    ]);

    // Act
    final usage = entries.usage();

    // Assert
    expect(entries.count(kind: MediaKind.image), 2);
    expect(entries.count(), 4);
    expect(entries.totalBytes(kind: MediaKind.image), 30);
    expect(entries.totalBytes(kind: MediaKind.document), 0);
    expect(entries.totalBytes(), 1330);
    expect(usage, const [
      MediaUsage(kind: MediaKind.image, count: 2, bytes: 30),
      MediaUsage(kind: MediaKind.video, count: 1, bytes: 1000),
      MediaUsage(kind: MediaKind.audio, count: 1, bytes: 300),
    ]);
  });

  test('a clear of one kind leaves the other kinds', () {
    // Arrange
    entries.saveAll([entryOf(path: 'a.png'), entryOf(path: 'c.mp4', kind: MediaKind.video)]);

    // Act
    entries.clear(kind: MediaKind.image);

    // Assert
    expect(entries.count(kind: MediaKind.image), 0);
    expect(entries.count(kind: MediaKind.video), 1);
  });

  test('a clear without kind deletes every entry', () {
    // Arrange
    entries.saveAll([entryOf(path: 'a.png'), entryOf(path: 'c.mp4', kind: MediaKind.video)]);

    // Act
    entries.clear();

    // Assert
    expect(entries.count(), 0);
  });

  test('the expired entries of a kind come the oldest expiry first', () {
    // Arrange
    entries.saveAll([
      entryOf(path: 'late.png', expiresAfter: const Duration(days: 2)),
      entryOf(path: 'early.png', expiresAfter: const Duration(days: 1)),
      entryOf(path: 'clip.mp4', kind: MediaKind.video, expiresAfter: const Duration(hours: 1)),
      entryOf(path: 'fresh.png', expiresAfter: const Duration(days: 9)),
    ]);
    final now = start.add(const Duration(days: 3));

    // Act
    final images = entries.expired(now: now, limit: 10, kind: MediaKind.image);
    final all = entries.expired(now: now, limit: 10);

    // Assert
    expect([for (final entry in images) entry.uri.path], ['/early.png', '/late.png']);
    expect([for (final entry in all) entry.uri.path], ['/clip.mp4', '/early.png', '/late.png']);
  });

  test('a use moves an entry to the end of the least recently used', () {
    // Arrange
    final a = entryOf(path: 'a.png');
    final b = entryOf(path: 'b.png', usedAfter: const Duration(hours: 1));
    entries.saveAll([a, b]);

    // Act
    entries.markUsed(keys: [a.id], at: start.add(const Duration(hours: 2)));

    // Assert
    expect([for (final entry in entries.leastRecentlyUsed(limit: 10)) entry.id], [b.id, a.id]);
  });

  test('the files of the entries are read by kind and by key', () {
    // Arrange
    final image = entryOf(path: 'a.png');
    final video = entryOf(path: 'c.mp4', kind: MediaKind.video);
    entries.saveAll([image, video]);

    // Act
    final videoFiles = entries.fileNames(kind: MediaKind.video);
    final ofKeys = entries.fileNamesOf([image.id, const MediaKey('missing')]);

    // Assert
    expect(videoFiles, [video.fileName]);
    expect(entries.fileNames(), unorderedEquals([image.fileName, video.fileName]));
    expect(ofKeys, [image.fileName]);
    expect(entries.fileNamesOf(const []), isEmpty);
  });

  test('a delete skips the keys not there', () {
    // Arrange
    final image = entryOf(path: 'a.png');
    entries.save(image);

    // Act
    entries
      ..delete([image.id, const MediaKey('missing')])
      ..delete(const []);

    // Assert
    expect(entries.find(image.id), isNull);
  });
}
