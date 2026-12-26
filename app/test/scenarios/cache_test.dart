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

import 'package:clock/clock.dart';
import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/cache/cache_environment.dart';
import 'package:fiber_app_network_media/src/image/background_blur_hash.dart';
import 'package:fiber_app_network_media/src/storage/file_image_storage.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_app_network_media/src/storage/stored_image.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cache_harness.dart';
import '../support/entries_in_memory.dart';
import '../support/eventually.dart';
import '../support/ranged_image.dart';

final DateTime _start = DateTime.utc(2026, 11, 2, 10);

Matcher _failsWith(NetworkImageErrorCode code) =>
    throwsA(isA<NetworkImageException>().having((error) => error.code, 'code', code));

final class _FullDisk implements ImageStorage {
  final FileImageStorage _files;
  final int room;

  _FullDisk({required Directory folder, required this.room}) : _files = FileImageStorage(() async => folder);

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
  }) {
    var written = 0;
    return _files.write(
      fileName: fileName,
      url: url,
      offset: offset,
      bytes: bytes.map((chunk) {
        written += chunk.length;
        if (written > room)
          throw const FileSystemException('No space left on device', '', OSError('No space left on device', 28));
        return chunk;
      }),
    );
  }

  @override
  Future<int?> partSizeOf(MediaFileName fileName) => _files.partSizeOf(fileName);

  @override
  ImagePart part(MediaFileName fileName) => _files.part(fileName);

  @override
  Future<ui.ImmutableBuffer> read(ImageLocation location) => _files.read(location);

  @override
  Future<void> delete(List<MediaFileName> fileNames) => _files.delete(fileNames);

  @override
  Future<List<MediaFileName>> fileNames() => _files.fileNames();
}

MediaEntry _rowOf({required String name, required DateTime expiresAt, String? fileName}) {
  final url = Uri.parse('https://example.com/$name');
  final key = MediaKey.of(url);
  return MediaEntry(
    id: key,
    url: url.toString(),
    byteSize: 1,
    fileName: MediaFileName(fileName ?? '${key.value}.png'),
    createdAt: _start,
    lastUsedAt: _start,
    expiresAt: expiresAt,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('an image is fresh until the microsecond before it expires, and asked '
      'again with its ETag at that very time', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/clip.png',
      route: RangedImage(bytes: patternOf(1000)).answer,
    );
    final url = harness.server.url('/clip.png');
    final image = await withClock(
      Clock.fixed(_start),
      () => harness.cache.image(url: url, ttl: const Duration(hours: 1)),
    );
    final expiry = image.expiresAt;

    // Act
    final before = withClock(
      Clock.fixed(expiry.subtract(const Duration(microseconds: 1))),
      () => harness.cache.peek(url),
    );
    final atExpiry = withClock(Clock.fixed(expiry), () => harness.cache.peek(url));
    await withClock(Clock.fixed(expiry), () => harness.cache.image(url: url));

    // Assert
    expect(before, isNotNull);
    expect(atExpiry, isNull);
    expect(harness.server.requests.last.headers['if-none-match'], '"v1"');
  });

  test('a clock moved forward expires the image, which a 304 keeps', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/clip.png',
      route: (request) async {
        if (request.headers.value('if-none-match') == '"v1"') {
          request.response.statusCode = HttpStatus.notModified;
        } else {
          request.response
            ..headers.set('etag', '"v1"')
            ..add(patternOf(1000));
        }
        await request.response.close();
      },
    );
    final url = harness.server.url('/clip.png');
    final first = await withClock(Clock.fixed(_start), () => harness.cache.image(url: url));

    // Act
    final later = await withClock(
      Clock.fixed(_start.add(const Duration(days: 400))),
      () => harness.cache.image(url: url),
    );

    // Assert
    expect(later.location, first.location);
    expect(harness.server.countOf('/clip.png'), 2);
  });

  test('a clock moved back keeps an image fresh for longer', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/clip.png',
      route: RangedImage(bytes: patternOf(1000)).answer,
    );
    final url = harness.server.url('/clip.png');
    await withClock(Clock.fixed(_start), () => harness.cache.image(url: url, ttl: const Duration(hours: 1)));

    // Act
    final peeked = withClock(Clock.fixed(_start.subtract(const Duration(days: 30))), () => harness.cache.peek(url));

    // Assert
    expect(peeked, isNotNull);
  });

  test('a clock moved back runs the purge at the next download instead of '
      'waiting a day', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server
      ..route(
        path: '/a.png',
        route: RangedImage(bytes: patternOf(100)).answer,
      )
      ..route(
        path: '/b.png',
        route: RangedImage(bytes: patternOf(100)).answer,
      );
    final later = _start.add(const Duration(days: 2));
    await withClock(Clock.fixed(later), () async {
      harness.cache.peek(harness.server.url('/a.png'));
      await harness.cache.image(url: harness.server.url('/a.png'));
      await pumpEventQueue();
    });
    final stale = _rowOf(name: 'old.png', expiresAt: _start.add(const Duration(hours: 12)));
    harness.entries.save(stale);

    // Act
    await withClock(Clock.fixed(_start.add(const Duration(days: 1))), () async {
      await harness.cache.image(url: harness.server.url('/b.png'));
      await eventually(condition: () => harness.entries.key(stale.id).get() == null);
    });

    // Assert
    expect(harness.entries.key(stale.id).get(), isNull);
  });

  test('the purge leaves alone an expired image downloading again', () async {
    // Arrange
    final harness = await CacheHarness.start();
    var served = 0;
    harness.server.route(
      path: '/clip.png',
      route: (request) async {
        served++;
        request.response.headers.set('etag', '"v$served"');
        request.response.contentLength = 3000;
        for (var i = 0; i < 3; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          request.response.add(shiftedPatternOf(length: 1000, seed: i));
          await request.response.flush();
        }
        await request.response.close();
      },
    );
    final url = harness.server.url('/clip.png');
    await withClock(Clock.fixed(_start), () => harness.cache.image(url: url, ttl: const Duration(hours: 1)));

    // Act
    final image = await withClock(Clock.fixed(_start.add(const Duration(days: 2))), () async {
      await harness.restart();
      return harness.cache.image(url: url);
    });
    await pumpEventQueue();

    // Assert
    final row = harness.entries.key(MediaKey.of(url)).get();
    expect(row, isNotNull);
    expect(File((image.location as LocalImageFile).path).lengthSync(), 3000);
    expect(row?.byteSize, 3000);
  });

  test('an image a controller holds is never deleted for room, even used '
      'least recently', () async {
    // Arrange
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(maxBytes: 2500));
    for (final name in ['a', 'b', 'c']) {
      harness.server.route(
        path: '/$name.png',
        route: RangedImage(bytes: patternOf(1000)).answer,
      );
    }
    final held = ImageDownloadController(url: harness.server.url('/a.png'));
    addTearDown(held.dispose);
    await withClock(Clock.fixed(_start), () async {
      held.start();
      await eventually(condition: () => held.value is ImageDownloadCompleted);
    });
    await withClock(
      Clock.fixed(_start.add(const Duration(minutes: 1))),
      () => harness.cache.image(url: harness.server.url('/b.png')),
    );

    // Act
    await withClock(Clock.fixed(_start.add(const Duration(minutes: 2))), () async {
      await harness.cache.image(url: harness.server.url('/c.png'));
      await eventually(condition: () => harness.entries.all.count() == 2);
    });

    // Assert
    final a = MediaKey.of(harness.server.url('/a.png'));
    final b = MediaKey.of(harness.server.url('/b.png'));
    expect(harness.entries.key(a).get(), isNotNull);
    expect(harness.entries.key(b).get(), isNull);
  });

  test('an image larger than the whole budget stays until the next '
      'download', () async {
    // Arrange
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(maxBytes: 10));
    harness.server
      ..route(
        path: '/a.png',
        route: RangedImage(bytes: patternOf(1000)).answer,
      )
      ..route(
        path: '/b.png',
        route: RangedImage(bytes: patternOf(1000)).answer,
      );
    final a = await harness.cache.image(url: harness.server.url('/a.png'));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final isKeptAfterItsDownload = File((a.location as LocalImageFile).path).existsSync();

    // Act
    await harness.cache.image(url: harness.server.url('/b.png'));

    // Assert
    expect(isKeptAfterItsDownload, isTrue);
    await eventually(condition: () => !File((a.location as LocalImageFile).path).existsSync());
    expect(harness.entries.all.count(), 1);
  });

  test('a full disk fails with the code storage and leaves no partial '
      'file', () async {
    // Arrange
    final harness = await CacheHarness.start();
    await NetworkImageCache.dispose();
    NetworkImageCache.startWith(
      options: const NetworkImageCacheOptions(),
      environment: CacheEnvironment(
        client: harness.client,
        isOwningClient: false,
        storage: (_) => _FullDisk(folder: harness.folder, room: 50000),
        encode: blurHashInBackground,
        entriesFactory: entriesInMemory,
      ),
    );
    harness.server.route(
      path: '/clip.png',
      route: RangedImage(bytes: patternOf(200000)).answer,
    );

    // Act
    final asking = harness.cache.image(url: harness.server.url('/clip.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.storage));
    expect(harness.fileNames, isEmpty);
  });

  test('a folder the app cannot write fails with the code storage', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/clip.png',
      route: RangedImage(bytes: patternOf(1000)).answer,
    );
    harness.cache.peek(harness.server.url('/x'));
    await pumpEventQueue();
    await Process.run('chmod', ['500', harness.folder.path]);
    addTearDown(() => Process.run('chmod', ['700', harness.folder.path]));

    // Act
    final asking = harness.cache.image(url: harness.server.url('/clip.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.storage));
    expect(harness.entries.all.count(), 0);
  });

  test('clear while downloads run keeps the files of the rows they save', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/old.png',
      route: RangedImage(bytes: patternOf(1000)).answer,
    );
    await harness.cache.image(url: harness.server.url('/old.png'));
    for (var i = 0; i < 3; i++) {
      harness.server.route(
        path: '/$i.png',
        route: (RangedImage(
          bytes: shiftedPatternOf(length: 100000, seed: i),
        )..chunkDelay = const Duration(milliseconds: 3)).answer,
      );
    }
    final running = [for (var i = 0; i < 3; i++) harness.cache.image(url: harness.server.url('/$i.png'))];
    await eventually(condition: () => harness.fileNames.length == 4);

    // Act
    await harness.cache.clear();
    final image = await Future.wait(running);

    // Assert
    expect(harness.entries.all.count(), 3);
    for (final image in image) {
      expect(File((image.location as LocalImageFile).path).existsSync(), isTrue);
    }
    expect(harness.fileNames, hasLength(3));
  });

  test('a launch after a crash deletes the partial files and downloads '
      'again a row whose file is gone', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/clip.png',
      route: RangedImage(bytes: patternOf(1000)).answer,
    );
    final url = harness.server.url('/clip.png');
    final key = MediaKey.of(url);
    harness.entries.save(
      MediaEntry(
        id: key,
        url: url.toString(),
        byteSize: 1000,
        fileName: MediaFileName('${key.value}.png'),
        createdAt: _start,
        lastUsedAt: _start,
        expiresAt: _start.add(const Duration(days: 3650)),
      ),
    );
    File('${harness.folder.path}/${key.value}.png.part').writeAsBytesSync(patternOf(400));

    // Act
    await harness.restart();
    final image = await harness.cache.image(url: url);

    // Assert
    expect(harness.server.countOf('/clip.png'), 1);
    expect(File((image.location as LocalImageFile).path).lengthSync(), 1000);
    await eventually(condition: () => harness.fileNames.every((name) => !name.endsWith('.part')));
  });

  test('five thousand files no row holds are deleted when the cache opens', () async {
    // Arrange
    final harness = await CacheHarness.start();
    for (var i = 0; i < 5000; i++) {
      File('${harness.folder.path}/orphan_$i.png').writeAsBytesSync([1]);
    }
    final stopwatch = Stopwatch()..start();

    // Act
    harness.cache.peek(Uri.parse('https://example.com/a.png'));
    await eventually(condition: () => harness.fileNames.isEmpty, within: const Duration(seconds: 30));
    stopwatch.stop();

    // Assert
    debugPrint('Orphan sweep of 5000 files: ${stopwatch.elapsedMilliseconds} ms');
    expect(harness.fileNames, isEmpty);
  });

  test('an image removed is downloaded again, and remove of a URL never seen '
      'does nothing', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/clip.png',
      route: RangedImage(bytes: patternOf(1000)).answer,
    );
    final url = harness.server.url('/clip.png');
    await harness.cache.image(url: url);

    // Act
    await harness.cache.remove(url);
    await harness.cache.remove(harness.server.url('/never.png'));
    await harness.cache.image(url: url);

    // Assert
    expect(harness.server.countOf('/clip.png'), 2);
    expect(harness.fileNames, hasLength(1));
  });

  test('the data of an image is unchanged by a cache restarted on the same '
      'rows', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/clip.png',
      route: RangedImage(bytes: patternOf(1000)).answer,
    );
    final url = harness.server.url('/clip.png');
    final first = await harness.cache.image(url: url);

    // Act
    await harness.restart();
    final second = await harness.cache.image(url: url);

    // Assert
    expect(second, first);
    expect(harness.server.countOf('/clip.png'), 1);
  });

  test('a cache disposed while its table opens runs nothing after', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.cache.peek(harness.server.url('/a.png'));

    // Act
    await NetworkImageCache.dispose();
    File('${harness.folder.path}/orphan.png').writeAsBytesSync([1]);
    await Future<void>.delayed(const Duration(milliseconds: 200));

    // Assert
    expect(harness.fileNames, ['orphan.png']);
  });
}
