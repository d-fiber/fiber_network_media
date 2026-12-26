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

import 'package:clock/clock.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_services_network_media/fiber_services_network_media.dart';
import 'package:fiber_services_network_media/src/files/device_files.dart' as browser;
import 'package:flutter_test/flutter_test.dart';

import '../../support/store_harness.dart';

/// The removals announced while the test runs.
List<MediaRemoval> _followRemovals() {
  final removals = <MediaRemoval>[];
  final subscription = mediaRemovals.listen(removals.add);
  addTearDown(subscription.cancel);
  return removals;
}

void main() {
  group('what is stored', () {
    test('all lists every medium, the one used least recently '
        'first', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final recent = await harness.keep(mediaAt(path: 'recent.png', usedAfter: const Duration(hours: 2)));
      final old = await harness.keep(mediaAt(path: 'old.png'));

      // Act
      final entries = harness.store.all.get();

      // Assert
      expect(entries, [StoredMedia.of(old), StoredMedia.of(recent)]);
    });

    test('a stored medium gives its URL, kind, type, size and dates', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt(path: 'clip.mp4', kind: MediaKind.video));

      // Act
      final media = harness.store.all.get().single;

      // Assert
      expect(media.url, Uri.parse('https://example.com/clip.mp4'));
      expect(media.kind, MediaKind.video);
      expect(media.mimeType, 'video/mp4');
      expect(media.byteSize, 10);
      expect(media.createdAt, start);
      expect(media.lastUsedAt, start);
      expect(media.expiresAt, start.add(const Duration(days: 30)));
    });

    test('a kind leaves the other kinds out', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt(path: 'a.png'));
      await harness.keep(mediaAt(path: 'b.mp4', kind: MediaKind.video));

      // Act
      final images = harness.store.kind(MediaKind.image).get();

      // Assert
      expect(images, [StoredMedia.of(image)]);
    });

    test('usage and the selections give the room each kind takes', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt(path: 'a.png', byteSize: 100));
      await harness.keep(mediaAt(path: 'b.png', byteSize: 50));
      await harness.keep(mediaAt(path: 'c.mp4', kind: MediaKind.video, byteSize: 1000));

      // Act
      final usage = harness.store.usage();
      final images = harness.store.kind(MediaKind.image).totalBytes();
      final all = harness.store.all.totalBytes();

      // Assert
      expect(usage, const [
        MediaUsage(kind: MediaKind.image, count: 2, bytes: 150),
        MediaUsage(kind: MediaKind.video, count: 1, bytes: 1000),
      ]);
      expect(images, 150);
      expect(all, 1150);
    });

    test('an empty store takes no room', () async {
      // Arrange
      final harness = await StoreHarness.start();

      // Act
      final entries = harness.store.all.get();

      // Assert
      expect(entries, isEmpty);
      expect(harness.store.usage(), isEmpty);
      expect(harness.store.all.totalBytes(), 0);
    });
  });

  group('delete', () {
    test('deletes every medium and its file', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt(path: 'a.png'));
      final video = await harness.keep(mediaAt(path: 'b.mp4', kind: MediaKind.video));

      // Act
      await harness.store.all.delete();

      // Assert
      expect(harness.entries.all.count(), 0);
      expect(await harness.hasFileOf(image), isFalse);
      expect(await harness.hasFileOf(video), isFalse);
    });

    test('of a kind leaves the media of the other kinds', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt(path: 'a.png'));
      final video = await harness.keep(mediaAt(path: 'b.mp4', kind: MediaKind.video));

      // Act
      await harness.store.kind(MediaKind.image).delete();

      // Assert
      expect(harness.entries.key(image.id).get(), isNull);
      expect(await harness.hasFileOf(image), isFalse);
      expect(harness.entries.key(video.id).get(), isNotNull);
      expect(await harness.hasFileOf(video), isTrue);
    });

    test('deletes more media than one batch holds', () async {
      // Arrange
      final harness = await StoreHarness.start();
      harness.entries.all.save([
        for (var index = 0; index < NetworkMediaStore.batchSize * 2 + 1; index++) mediaAt(path: '$index.png'),
      ]);

      // Act
      await harness.store.all.delete();

      // Assert
      expect(harness.entries.all.count(), 0);
    });

    test('tells the app every medium it deleted', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt(path: 'a.png'));
      final removals = _followRemovals();

      // Act
      await harness.store.all.delete();

      // Assert
      expect(removals.single.urlsOf(MediaKind.image), [image.uri]);
    });

    test('in a browser deletes the rows alone', () async {
      // Arrange
      final store = NetworkMediaStore.of(browser.deviceFilesOf);
      await store.initialize(isInMemory: true);
      addTearDown(store.dispose);
      final entries = MediaEntries();
      await entries.initialize(isInMemory: true);
      addTearDown(entries.dispose);
      entries.save(mediaAt(path: 'a.png', byteSize: 0));

      // Act
      await store.all.delete();

      // Assert
      expect(entries.all.count(), 0);
    });
  });

  group('a URL', () {
    test('deletes the medium of a URL and its file', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final removed = await harness.keep(mediaAt(path: 'a.png'));
      final kept = await harness.keep(mediaAt(path: 'b.png'));
      final removals = _followRemovals();

      // Act
      await harness.store.url(removed.uri).delete();

      // Assert
      expect(harness.entries.key(removed.id).get(), isNull);
      expect(await harness.hasFileOf(removed), isFalse);
      expect(harness.entries.key(kept.id).get(), isNotNull);
      expect(removals.single.entries.single.id, removed.id);
    });

    test('of a URL not stored does nothing', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt(path: 'a.png'));
      final removals = _followRemovals();

      // Act
      await harness.store.url(Uri.parse('https://example.com/none.png')).delete();

      // Assert
      expect(harness.entries.all.count(), 1);
      expect(removals, isEmpty);
    });
  });

  group('prune', () {
    test('expired deletes the expired media only', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final expired = await harness.keep(mediaAt(path: 'old.png', expiresAfter: const Duration(days: 1)));
      final fresh = await harness.keep(mediaAt(path: 'new.png', expiresAfter: const Duration(days: 9)));

      // Act
      await withClock(Clock.fixed(start.add(const Duration(days: 2))), harness.store.expired().delete);

      // Assert
      expect(harness.entries.key(expired.id).get(), isNull);
      expect(await harness.hasFileOf(expired), isFalse);
      expect(harness.entries.key(fresh.id).get(), isNotNull);
    });

    test('expired of a kind leaves the other kinds', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt(path: 'a.png', expiresAfter: const Duration(days: 1)));
      final video = await harness.keep(
        mediaAt(path: 'b.mp4', kind: MediaKind.video, expiresAfter: const Duration(days: 1)),
      );

      // Act
      await withClock(
        Clock.fixed(start.add(const Duration(days: 2))),
        () => harness.store.expired(kind: MediaKind.video).delete(),
      );

      // Assert
      expect(harness.entries.key(image.id).get(), isNotNull);
      expect(harness.entries.key(video.id).get(), isNull);
    });

    test('olderThan deletes the media unused for that long', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final unused = await harness.keep(mediaAt(path: 'unused.png'));
      final used = await harness.keep(mediaAt(path: 'used.png', usedAfter: const Duration(days: 25)));

      // Act
      await withClock(
        Clock.fixed(start.add(const Duration(days: 31))),
        () => harness.store.olderThan(age: const Duration(days: 30)).delete(),
      );

      // Assert
      expect(harness.entries.key(unused.id).get(), isNull);
      expect(await harness.hasFileOf(unused), isFalse);
      expect(harness.entries.key(used.id).get(), isNotNull);
      expect(await harness.hasFileOf(used), isTrue);
    });

    test('keepUnder deletes the media used least recently until the files '
        'fit', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final oldest = await harness.keep(mediaAt(path: '1.png', byteSize: 100));
      final middle = await harness.keep(mediaAt(path: '2.png', byteSize: 100, usedAfter: const Duration(hours: 1)));
      final newest = await harness.keep(mediaAt(path: '3.png', byteSize: 100, usedAfter: const Duration(hours: 2)));

      // Act
      await harness.store.keepUnder(maxBytes: 150);

      // Assert
      expect(harness.entries.key(oldest.id).get(), isNull);
      expect(harness.entries.key(middle.id).get(), isNull);
      expect(harness.entries.key(newest.id).get(), isNotNull);
      expect(harness.store.all.totalBytes(), 100);
    });

    test('keepUnder of a kind counts and deletes that kind only', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final video = await harness.keep(mediaAt(path: 'a.mp4', kind: MediaKind.video, byteSize: 1000));
      final image = await harness.keep(mediaAt(path: 'b.png', byteSize: 100, usedAfter: const Duration(hours: 1)));

      // Act
      await harness.store.keepUnder(maxBytes: 50, kind: MediaKind.image);

      // Assert
      expect(harness.entries.key(image.id).get(), isNull);
      expect(harness.entries.key(video.id).get(), isNotNull);
    });

    test('keepUnder already under the budget deletes nothing', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt(path: 'a.png', byteSize: 100));
      final removals = _followRemovals();

      // Act
      await harness.store.keepUnder(maxBytes: 100);

      // Assert
      expect(harness.entries.all.count(), 1);
      expect(removals, isEmpty);
    });
  });
  group('selectors', () {
    test('a URL gives its medium, and null once deleted', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt(path: 'a.png'));

      // Act
      final before = harness.store.url(image.uri).get();
      await harness.store.url(image.uri).delete();

      // Assert
      expect(before, StoredMedia.of(image));
      expect(harness.store.url(image.uri).get(), isNull);
      expect(harness.store.url(image.uri).exists(), isFalse);
    });

    test('a kind counts its media alone', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt(path: 'a.png'));
      await harness.keep(mediaAt(path: 'b.mp4', kind: MediaKind.video));

      // Act
      final videos = harness.store.kind(MediaKind.video).count();

      // Assert
      expect(videos, 1);
      expect(harness.store.all.count(), 2);
    });

    test('expired lists, counts and measures the expired media only', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final expired = await harness.keep(mediaAt(path: 'old.png', byteSize: 7, expiresAfter: const Duration(days: 1)));
      await harness.keep(mediaAt(path: 'new.png', expiresAfter: const Duration(days: 9)));

      // Act
      final selection = harness.store.expired();
      final read = withClock(Clock.fixed(start.add(const Duration(days: 2))), selection.get);
      final count = withClock(Clock.fixed(start.add(const Duration(days: 2))), selection.count);
      final bytes = withClock(Clock.fixed(start.add(const Duration(days: 2))), selection.totalBytes);

      // Assert
      expect(read, [StoredMedia.of(expired)]);
      expect(count, 1);
      expect(bytes, 7);
    });

    test('olderThan lists the media unused for that long, the one used least recently first', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final oldest = await harness.keep(mediaAt(path: 'a.png'));
      final old = await harness.keep(mediaAt(path: 'b.png', usedAfter: const Duration(days: 1)));
      await harness.keep(mediaAt(path: 'c.png', usedAfter: const Duration(days: 40)));

      // Act
      final read = withClock(
        Clock.fixed(start.add(const Duration(days: 35))),
        () => harness.store.olderThan(age: const Duration(days: 30)).get(),
      );

      // Assert
      expect(read, [StoredMedia.of(oldest), StoredMedia.of(old)]);
    });
  });

  group('setup', () {
    test('isInitialized turns true once initialize completes, and false after dispose', () async {
      // Arrange
      final store = NetworkMediaStore.of(browser.deviceFilesOf);

      // Act
      await store.initialize(isInMemory: true);
      final isInitialized = store.isInitialized.value;
      await store.dispose();

      // Assert
      expect(isInitialized, isTrue);
      expect(store.isInitialized.value, isFalse);
    });

    test('a selector before initialize throws a NotInitializedError', () {
      // Arrange
      final store = NetworkMediaStore.of(browser.deviceFilesOf);

      // Act
      StoredMediaSelection read() => store.all;

      // Assert
      expect(read, throwsA(isA<NotInitializedError>()));
    });
  });
}
