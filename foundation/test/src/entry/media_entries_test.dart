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

  setUp(() async {
    entries = MediaEntries();
    await entries.initialize(isInMemory: true);
  });
  tearDown(() => entries.dispose());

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
      final read = entries.url(Uri.parse('https://example.com/cover.png')).get();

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
      final read = entries.key(video.id).get();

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
      final read = entries.key(audio.id).get();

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
      final read = entries.key(document.id).get();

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
      final read = entries.key(other.id).get();

      // Assert
      expect(read?.kind, MediaKind.other);
      expect(read?.byteSize, 42);
      expect(read?.extras, isNull);
    });
  });

  test('the counts and the sizes are read per kind, and for all', () {
    // Arrange
    entries.all.save([
      entryOf(path: 'a.png', byteSize: 10),
      entryOf(path: 'b.png', byteSize: 20),
      entryOf(path: 'c.mp4', kind: MediaKind.video, byteSize: 1000),
      entryOf(path: 'd.mp3', kind: MediaKind.audio, byteSize: 300),
    ]);

    // Act
    final usage = entries.usage();

    // Assert
    expect(entries.kind(MediaKind.image).count(), 2);
    expect(entries.all.count(), 4);
    expect(entries.kind(MediaKind.image).totalBytes(), 30);
    expect(entries.kind(MediaKind.document).totalBytes(), 0);
    expect(entries.all.totalBytes(), 1330);
    expect(usage, const [
      MediaUsage(kind: MediaKind.image, count: 2, bytes: 30),
      MediaUsage(kind: MediaKind.video, count: 1, bytes: 1000),
      MediaUsage(kind: MediaKind.audio, count: 1, bytes: 300),
    ]);
  });

  test('a delete of one kind leaves the other kinds', () {
    // Arrange
    entries.all.save([entryOf(path: 'a.png'), entryOf(path: 'c.mp4', kind: MediaKind.video)]);

    // Act
    entries.kind(MediaKind.image).delete();

    // Assert
    expect(entries.kind(MediaKind.image).count(), 0);
    expect(entries.kind(MediaKind.video).count(), 1);
  });

  test('a delete of all deletes every entry', () {
    // Arrange
    entries.all.save([entryOf(path: 'a.png'), entryOf(path: 'c.mp4', kind: MediaKind.video)]);

    // Act
    entries.all.delete();

    // Assert
    expect(entries.all.count(), 0);
  });

  test('the expired entries of a kind come the oldest expiry first', () {
    // Arrange
    entries.all.save([
      entryOf(path: 'late.png', expiresAfter: const Duration(days: 2)),
      entryOf(path: 'early.png', expiresAfter: const Duration(days: 1)),
      entryOf(path: 'clip.mp4', kind: MediaKind.video, expiresAfter: const Duration(hours: 1)),
      entryOf(path: 'fresh.png', expiresAfter: const Duration(days: 9)),
    ]);
    final now = start.add(const Duration(days: 3));

    // Act
    final images = entries.kind(MediaKind.image).expired(now: now, limit: 10);
    final all = entries.all.expired(now: now, limit: 10);

    // Assert
    expect(images.map((entry) => entry.uri.path).toList(), ['/early.png', '/late.png']);
    expect(all.map((entry) => entry.uri.path).toList(), ['/clip.mp4', '/early.png', '/late.png']);
  });

  test('a use moves an entry to the end of the least recently used', () {
    // Arrange
    final a = entryOf(path: 'a.png');
    final b = entryOf(path: 'b.png', usedAfter: const Duration(hours: 1));
    entries.all.save([a, b]);

    // Act
    entries.keys([a.id]).markUsed(start.add(const Duration(hours: 2)));

    // Assert
    expect(entries.all.oldestUsed(10).map((entry) => entry.id).toList(), [b.id, a.id]);
  });

  test('the files of the entries are read by kind and by key', () {
    // Arrange
    final image = entryOf(path: 'a.png');
    final video = entryOf(path: 'c.mp4', kind: MediaKind.video);
    entries.all.save([image, video]);

    // Act
    final videoFiles = entries.kind(MediaKind.video).fileNames();
    final ofKeys = entries.keys([image.id, const MediaKey('missing')]).fileNames();

    // Assert
    expect(videoFiles, [video.fileName]);
    expect(entries.all.fileNames(), unorderedEquals([image.fileName, video.fileName]));
    expect(ofKeys, [image.fileName]);
    expect(entries.keys(const []).fileNames(), isEmpty);
  });

  test('a delete skips the keys not there', () {
    // Arrange
    final image = entryOf(path: 'a.png');
    entries.save(image);

    // Act
    entries.keys([image.id, const MediaKey('missing')]).delete();
    entries.keys(const []).delete();

    // Assert
    expect(entries.key(image.id).get(), isNull);
  });
  test('the expired entries of a kind are those of that kind alone', () {
    // Arrange
    entries.all.save([
      entryOf(path: 'old.png', expiresAfter: const Duration(hours: 1)),
      entryOf(path: 'old.mp4', kind: MediaKind.video, expiresAfter: const Duration(hours: 1)),
    ]);

    // Act
    final videos = entries.kind(MediaKind.video).expired(now: start.add(const Duration(days: 1)), limit: 10);

    // Assert
    expect(videos.map((entry) => entry.uri.path).toList(), ['/old.mp4']);
  });

  test('the oldest used of a kind come the one used least recently first', () {
    // Arrange
    final later = entryOf(path: 'late.mp4', kind: MediaKind.video, usedAfter: const Duration(hours: 2));
    final early = entryOf(path: 'early.mp4', kind: MediaKind.video, usedAfter: const Duration(hours: 1));
    entries.all.save([later, early, entryOf(path: 'first.png')]);

    // Act
    final videos = entries.kind(MediaKind.video).oldestUsed(10);

    // Assert
    expect(videos.map((entry) => entry.id).toList(), [early.id, later.id]);
  });

  test('a mark of use of a kind leaves the other kinds', () {
    // Arrange
    final image = entryOf(path: 'a.png');
    final video = entryOf(path: 'c.mp4', kind: MediaKind.video);
    entries.all.save([image, video]);
    final now = start.add(const Duration(days: 1));

    // Act
    entries.kind(MediaKind.video).markUsed(now);

    // Assert
    expect(entries.key(video.id).get()?.lastUsedAt, now);
    expect(entries.key(image.id).get()?.lastUsedAt, start);
  });

  test('the entries of some keys are read, counted and checked by those keys alone', () {
    // Arrange
    final a = entryOf(path: 'a.png');
    final b = entryOf(path: 'b.png');
    entries.all.save([a, b]);

    // Act
    final selected = entries.keys([b.id, const MediaKey('missing')]);

    // Assert
    expect(selected.get().map((entry) => entry.id).toList(), [b.id]);
    expect(selected.count(), 1);
    expect(selected.exists(), isTrue);
    expect(entries.keys(const []).exists(), isFalse);
  });

  test('a stream of a kind gives its entries now, then after each write', () async {
    // Arrange
    final image = entryOf(path: 'a.png');
    final seen = <List<MediaEntry>>[];
    final subscription = entries.kind(MediaKind.image).stream().listen(seen.add);
    await pumpEventQueue();

    // Act
    entries.save(image);
    await pumpEventQueue();
    await subscription.cancel();

    // Assert
    expect(seen.map((list) => list.map((entry) => entry.id).toList()).toList(), [
      <MediaKey>[],
      [image.id],
    ]);
  });

  test('the entry of a key is deleted through its key', () {
    // Arrange
    final image = entryOf(path: 'a.png');
    entries.save(image);

    // Act
    entries.key(image.id).delete();

    // Assert
    expect(entries.url(image.uri).get(), isNull);
  });

  group('setup', () {
    test('a read before initialize throws a NotInitializedError naming the entries', () {
      // Arrange
      final fresh = MediaEntries();

      // Act
      MediaEntrySelection read() => fresh.all;

      // Assert
      expect(read, throwsA(isA<NotInitializedError>().having((error) => error.name, 'name', 'MediaEntries')));
      expect(fresh.isInitialized.value, isFalse);
    });

    test('isInitialized turns true once initialize completes, and false after dispose', () async {
      // Arrange
      final fresh = MediaEntries();

      // Act
      await fresh.initialize(isInMemory: true);
      final isInitialized = fresh.isInitialized.value;
      await fresh.dispose();

      // Assert
      expect(isInitialized, isTrue);
      expect(fresh.isInitialized.value, isFalse);
      expect(() => fresh.key(const MediaKey('a')), throwsA(isA<NotInitializedError>()));
    });

    test('initialize after dispose sets the entries up again', () async {
      // Arrange
      final fresh = MediaEntries();
      await fresh.initialize(isInMemory: true);
      await fresh.dispose();

      // Act
      await fresh.initialize(isInMemory: true);
      fresh.save(entryOf(path: 'a.png'));

      // Assert
      expect(fresh.all.count(), 1);
      await fresh.dispose();
    });

    test('the entries of a cache are built through the interface', () async {
      // Arrange
      final cache = MediaCacheEntries();

      // Act
      await cache.initialize(isInMemory: true);

      // Assert
      expect(cache, isA<MediaEntries>());
      expect(cache.isInitialized.value, isTrue);
      await cache.dispose();
    });
  });
}
