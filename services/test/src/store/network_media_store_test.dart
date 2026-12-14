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
  final subscription = NetworkMediaChanges.removals.listen(removals.add);
  addTearDown(subscription.cancel);
  return removals;
}

void main() {
  group('what is stored', () {
    test('entries lists every medium, the one used least recently '
        'first', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final recent = await harness.keep(mediaAt('recent.png', usedAfter: const Duration(hours: 2)));
      final old = await harness.keep(mediaAt('old.png'));

      // Act
      final entries = harness.store.entries();

      // Assert
      expect(entries, [StoredMedia.of(old), StoredMedia.of(recent)]);
    });

    test('a stored medium gives its URL, kind, type, size and dates', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt('clip.mp4', kind: MediaKind.video));

      // Act
      final media = harness.store.entries().single;

      // Assert
      expect(media.url, Uri.parse('https://example.com/clip.mp4'));
      expect(media.kind, MediaKind.video);
      expect(media.mimeType, 'video/mp4');
      expect(media.byteSize, 10);
      expect(media.createdAt, start);
      expect(media.lastUsedAt, start);
      expect(media.expiresAt, start.add(const Duration(days: 30)));
    });

    test('entries of a kind leaves the other kinds out', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt('a.png'));
      await harness.keep(mediaAt('b.mp4', kind: MediaKind.video));

      // Act
      final images = harness.store.entries(kind: MediaKind.image);

      // Assert
      expect(images, [StoredMedia.of(image)]);
    });

    test('usage and totalBytes give the room each kind takes', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt('a.png', byteSize: 100));
      await harness.keep(mediaAt('b.png', byteSize: 50));
      await harness.keep(mediaAt('c.mp4', kind: MediaKind.video, byteSize: 1000));

      // Act
      final usage = harness.store.usage();
      final images = harness.store.totalBytes(kind: MediaKind.image);
      final all = harness.store.totalBytes();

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
      final entries = harness.store.entries();

      // Assert
      expect(entries, isEmpty);
      expect(harness.store.usage(), isEmpty);
      expect(harness.store.totalBytes(), 0);
    });
  });

  group('clear', () {
    test('deletes every medium and its file', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt('a.png'));
      final video = await harness.keep(mediaAt('b.mp4', kind: MediaKind.video));

      // Act
      await harness.store.clear();

      // Assert
      expect(harness.entries.count(), 0);
      expect(await harness.hasFileOf(image), isFalse);
      expect(await harness.hasFileOf(video), isFalse);
    });

    test('of a kind leaves the media of the other kinds', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt('a.png'));
      final video = await harness.keep(mediaAt('b.mp4', kind: MediaKind.video));

      // Act
      await harness.store.clear(kind: MediaKind.image);

      // Assert
      expect(harness.entries.find(image.id), isNull);
      expect(await harness.hasFileOf(image), isFalse);
      expect(harness.entries.find(video.id), isNotNull);
      expect(await harness.hasFileOf(video), isTrue);
    });

    test('deletes more media than one batch holds', () async {
      // Arrange
      final harness = await StoreHarness.start();
      harness.entries.saveAll([
        for (var index = 0; index < NetworkMediaStore.batchSize * 2 + 1; index++) mediaAt('$index.png'),
      ]);

      // Act
      await harness.store.clear();

      // Assert
      expect(harness.entries.count(), 0);
    });

    test('tells the app every medium it deleted', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt('a.png'));
      final removals = _followRemovals();

      // Act
      await harness.store.clear();

      // Assert
      expect(removals.single.urlsOf(MediaKind.image), [image.uri]);
    });

    test('in a browser deletes the rows alone', () async {
      // Arrange
      final entries = await MediaEntries.inMemory();
      final store = NetworkMediaStore.of(entries: entries, files: browser.deviceFilesOf);
      addTearDown(store.close);
      entries.save(mediaAt('a.png', byteSize: 0));

      // Act
      await store.clear();

      // Assert
      expect(entries.count(), 0);
    });
  });

  group('remove', () {
    test('deletes the medium of a URL and its file', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final removed = await harness.keep(mediaAt('a.png'));
      final kept = await harness.keep(mediaAt('b.png'));
      final removals = _followRemovals();

      // Act
      await harness.store.remove(removed.uri);

      // Assert
      expect(harness.entries.find(removed.id), isNull);
      expect(await harness.hasFileOf(removed), isFalse);
      expect(harness.entries.find(kept.id), isNotNull);
      expect(removals.single.entries.single.id, removed.id);
    });

    test('of a URL not stored does nothing', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt('a.png'));
      final removals = _followRemovals();

      // Act
      await harness.store.remove(Uri.parse('https://example.com/none.png'));

      // Assert
      expect(harness.entries.count(), 1);
      expect(removals, isEmpty);
    });
  });

  group('prune', () {
    test('pruneExpired deletes the expired media only', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final expired = await harness.keep(mediaAt('old.png', expiresAfter: const Duration(days: 1)));
      final fresh = await harness.keep(mediaAt('new.png', expiresAfter: const Duration(days: 9)));

      // Act
      await withClock(Clock.fixed(start.add(const Duration(days: 2))), harness.store.pruneExpired);

      // Assert
      expect(harness.entries.find(expired.id), isNull);
      expect(await harness.hasFileOf(expired), isFalse);
      expect(harness.entries.find(fresh.id), isNotNull);
    });

    test('pruneExpired of a kind leaves the other kinds', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final image = await harness.keep(mediaAt('a.png', expiresAfter: const Duration(days: 1)));
      final video = await harness.keep(mediaAt('b.mp4', kind: MediaKind.video, expiresAfter: const Duration(days: 1)));

      // Act
      await withClock(
        Clock.fixed(start.add(const Duration(days: 2))),
        () => harness.store.pruneExpired(kind: MediaKind.video),
      );

      // Assert
      expect(harness.entries.find(image.id), isNotNull);
      expect(harness.entries.find(video.id), isNull);
    });

    test('pruneOlderThan deletes the media unused for that long', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final unused = await harness.keep(mediaAt('unused.png'));
      final used = await harness.keep(mediaAt('used.png', usedAfter: const Duration(days: 25)));

      // Act
      await withClock(
        Clock.fixed(start.add(const Duration(days: 31))),
        () => harness.store.pruneOlderThan(const Duration(days: 30)),
      );

      // Assert
      expect(harness.entries.find(unused.id), isNull);
      expect(await harness.hasFileOf(unused), isFalse);
      expect(harness.entries.find(used.id), isNotNull);
      expect(await harness.hasFileOf(used), isTrue);
    });

    test('keepUnder deletes the media used least recently until the files '
        'fit', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final oldest = await harness.keep(mediaAt('1.png', byteSize: 100));
      final middle = await harness.keep(mediaAt('2.png', byteSize: 100, usedAfter: const Duration(hours: 1)));
      final newest = await harness.keep(mediaAt('3.png', byteSize: 100, usedAfter: const Duration(hours: 2)));

      // Act
      await harness.store.keepUnder(maxBytes: 150);

      // Assert
      expect(harness.entries.find(oldest.id), isNull);
      expect(harness.entries.find(middle.id), isNull);
      expect(harness.entries.find(newest.id), isNotNull);
      expect(harness.store.totalBytes(), 100);
    });

    test('keepUnder of a kind counts and deletes that kind only', () async {
      // Arrange
      final harness = await StoreHarness.start();
      final video = await harness.keep(mediaAt('a.mp4', kind: MediaKind.video, byteSize: 1000));
      final image = await harness.keep(mediaAt('b.png', byteSize: 100, usedAfter: const Duration(hours: 1)));

      // Act
      await harness.store.keepUnder(maxBytes: 50, kind: MediaKind.image);

      // Assert
      expect(harness.entries.find(image.id), isNull);
      expect(harness.entries.find(video.id), isNotNull);
    });

    test('keepUnder already under the budget deletes nothing', () async {
      // Arrange
      final harness = await StoreHarness.start();
      await harness.keep(mediaAt('a.png', byteSize: 100));
      final removals = _followRemovals();

      // Act
      await harness.store.keepUnder(maxBytes: 100);

      // Assert
      expect(harness.entries.count(), 1);
      expect(removals, isEmpty);
    });
  });
}
