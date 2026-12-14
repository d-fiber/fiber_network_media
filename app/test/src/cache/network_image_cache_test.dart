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
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/cache_harness.dart';
import '../../support/eventually.dart';
import '../../support/test_images.dart';

final DateTime _start = DateTime.utc(2026, 11, 2, 10);

Matcher _failsWith(NetworkImageErrorCode code) =>
    throwsA(isA<NetworkImageException>().having((error) => error.code, 'code', code));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late Uint8List png;

  setUpAll(() async => png = await pngOf(width: 64, height: 48));

  test('an image is downloaded once, then read from its file', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');

    // Act
    final first = await harness.cache.image(url: url);
    final second = await harness.cache.image(url: url);

    // Assert
    expect(harness.server.countOf('/a.png'), 1);
    expect(second, first);
    expect(first.width, 64);
    expect(first.height, 48);
    expect(first.byteSize, png.length);
    expect(first.contentType, 'image/png');
    expect(first.blurHash?.isValid, isTrue);
    final location = first.location as LocalImageFile;
    expect(File(location.path).readAsBytesSync(), png);
    expect(location.path, endsWith('.png'));
  });

  test('an image is kept 30 days by default', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: png);

    // Act
    final image = await withClock(Clock.fixed(_start), () => harness.cache.image(url: harness.server.url('/a.png')));

    // Assert
    expect(image.createdAt, _start);
    expect(image.expiresAt, _start.add(const Duration(days: 30)));
    expect(NetworkImageCacheOptions.defaultTtl, const Duration(days: 30));
  });

  test('the time to live of the options applies to every image', () async {
    // Arrange
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(ttl: Duration(days: 7)));
    harness.server.serveBytes(path: '/a.png', bytes: png);

    // Act
    final image = await withClock(Clock.fixed(_start), () => harness.cache.image(url: harness.server.url('/a.png')));

    // Assert
    expect(image.expiresAt, _start.add(const Duration(days: 7)));
  });

  test('the time to live of a request wins over the options', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: png);

    // Act
    final image = await withClock(
      Clock.fixed(_start),
      () => harness.cache.image(url: harness.server.url('/a.png'), ttl: const Duration(hours: 1)),
    );

    // Assert
    expect(image.expiresAt, _start.add(const Duration(hours: 1)));
  });

  test('an expired image is revalidated, and a 304 keeps its file', () async {
    // Arrange
    final harness = await CacheHarness.start();
    var bodies = 0;
    harness.server.route(
      path: '/a.png',
      route: (request) async {
        if (request.headers.value('if-none-match') == '"v1"') {
          request.response.statusCode = HttpStatus.notModified;
        } else {
          bodies++;
          request.response
            ..headers.set('etag', '"v1"')
            ..add(png);
        }
        await request.response.close();
      },
    );
    final url = harness.server.url('/a.png');
    final first = await withClock(
      Clock.fixed(_start),
      () => harness.cache.image(url: url, ttl: const Duration(hours: 1)),
    );
    final later = _start.add(const Duration(hours: 2));

    // Act
    final second = await withClock(
      Clock.fixed(later),
      () => harness.cache.image(url: url, ttl: const Duration(hours: 1)),
    );

    // Assert
    expect(bodies, 1);
    expect(harness.server.countOf('/a.png'), 2);
    expect(second.location, first.location);
    expect(second.expiresAt, later.add(const Duration(hours: 1)));
    expect(second.blurHash, first.blurHash);
  });

  test('an expired image that changed is replaced', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final other = await pngOf(width: 20, height: 10);
    var served = png;
    harness.server.route(
      path: '/a.png',
      route: (request) async {
        request.response
          ..headers.set('etag', '"${served.length}"')
          ..add(served);
        await request.response.close();
      },
    );
    final url = harness.server.url('/a.png');
    await withClock(Clock.fixed(_start), () => harness.cache.image(url: url, ttl: const Duration(hours: 1)));
    served = other;

    // Act
    final image = await withClock(
      Clock.fixed(_start.add(const Duration(hours: 2))),
      () => harness.cache.image(url: url),
    );

    // Assert
    expect(image.width, 20);
    expect(image.byteSize, other.length);
    expect(harness.server.requests.last.headers['if-none-match'], '"${png.length}"');
  });

  test('twenty requests of one URL at once make one download', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/a.png',
      route: (request) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        request.response.add(png);
        await request.response.close();
      },
    );
    final url = harness.server.url('/a.png');

    // Act
    final image = await Future.wait([for (var i = 0; i < 20; i++) harness.cache.image(url: url)]);

    // Assert
    expect(harness.server.countOf('/a.png'), 1);
    expect(image.toSet(), hasLength(1));
  });

  test('a download stops once its only caller cancelled', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/slow.png',
      route: (request) async {
        request.response
          ..contentLength = png.length * 100
          ..add(png);
        await request.response.flush();
        await Future<void>.delayed(const Duration(seconds: 3));
      },
    );
    final cancellation = ImageCancellation();
    final waiting = harness.cache.image(url: harness.server.url('/slow.png'), cancellation: cancellation);
    await eventually(condition: () => harness.fileNames.isNotEmpty);

    // Act
    cancellation.cancel();

    // Assert
    await expectLater(waiting, _failsWith(NetworkImageErrorCode.cancelled));
    await eventually(condition: () => harness.fileNames.isEmpty);
    expect(harness.entries.count(), 0);
  });

  test('a download goes on while another caller still waits', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/a.png',
      route: (request) async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        request.response.add(png);
        await request.response.close();
      },
    );
    final url = harness.server.url('/a.png');
    final cancellation = ImageCancellation();
    final leaving = harness.cache.image(url: url, cancellation: cancellation);
    final staying = harness.cache.image(url: url, cancellation: ImageCancellation());
    await eventually(condition: () => harness.server.requests.isNotEmpty);

    // Act
    cancellation.cancel();

    // Assert
    await expectLater(leaving, _failsWith(NetworkImageErrorCode.cancelled));
    expect((await staying).width, 64);
  });

  test('bytes that are no image fail and leave nothing behind', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: Uint8List.fromList(List.filled(300, 7)));

    // Act
    final asking = harness.cache.image(url: harness.server.url('/a.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.undecodable));
    expect(harness.fileNames, isEmpty);
    expect(harness.entries.count(), 0);
  });

  test('a missing image fails with its status and is not kept', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final asking = harness.cache.image(url: harness.server.url('/none.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.httpStatus));
    expect(harness.entries.count(), 0);
  });

  test('a row whose file was deleted downloads the image again', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    final first = await harness.cache.image(url: url);
    File((first.location as LocalImageFile).path).deleteSync();

    // Act
    final second = await harness.cache.image(url: url);

    // Assert
    expect(harness.server.countOf('/a.png'), 2);
    expect(File((second.location as LocalImageFile).path).existsSync(), isTrue);
  });

  test('a file cut short is downloaded again', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    final first = await harness.cache.image(url: url);
    File((first.location as LocalImageFile).path).writeAsBytesSync(png.sublist(0, 10));

    // Act
    final second = await harness.cache.image(url: url);

    // Assert
    expect(harness.server.countOf('/a.png'), 2);
    expect(File((second.location as LocalImageFile).path).lengthSync(), png.length);
  });

  test('a file no row holds is deleted when the cache opens', () async {
    // Arrange
    final harness = await CacheHarness.start();
    File('${harness.folder.path}/orphan.png').writeAsBytesSync(png);

    // Act
    harness.cache.peek(harness.server.url('/a.png'));

    // Assert
    await eventually(condition: () => harness.fileNames.isEmpty);
  });

  test('expired images and their files are deleted when the cache opens', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server
      ..serveBytes(path: '/a.png', bytes: png)
      ..serveBytes(path: '/b.png', bytes: png);
    await withClock(Clock.fixed(_start), () async {
      await harness.cache.image(url: harness.server.url('/a.png'), ttl: const Duration(days: 1));
      await harness.cache.image(url: harness.server.url('/b.png'), ttl: const Duration(days: 60));
    });

    // Act
    await withClock(Clock.fixed(_start.add(const Duration(days: 2))), () async {
      await harness.restart();
      harness.cache.peek(harness.server.url('/a.png'));
      await eventually(condition: () => harness.fileNames.length == 1);
    });

    // Assert
    expect(harness.entries.count(), 1);
    expect(harness.entries.find(MediaKey.of(harness.server.url('/b.png'))), isNotNull);
  });

  test('past the size, the images used least recently are deleted', () async {
    // Arrange
    final harness = await CacheHarness.start(options: NetworkImageCacheOptions(maxBytes: png.length * 2));
    for (final name in ['a', 'b', 'c']) {
      harness.server.serveBytes(path: '/$name.png', bytes: png);
    }
    Uri url(String name) => harness.server.url('/$name.png');
    await withClock(Clock.fixed(_start), () => harness.cache.image(url: url('a')));
    await withClock(Clock.fixed(_start.add(const Duration(minutes: 1))), () => harness.cache.image(url: url('b')));
    await withClock(Clock.fixed(_start.add(const Duration(minutes: 2))), () => harness.cache.image(url: url('a')));
    await pumpEventQueue();

    // Act
    await withClock(Clock.fixed(_start.add(const Duration(minutes: 3))), () async {
      await harness.cache.image(url: url('c'));
      await eventually(condition: () => harness.entries.count() == 2 && harness.fileNames.length == 2);
    });

    // Assert
    expect(harness.entries.find(MediaKey.of(url('b'))), isNull);
    expect(harness.entries.find(MediaKey.of(url('a'))), isNotNull);
    expect(harness.fileNames, hasLength(2));
  });

  test('peek gives the stored image at once, and nothing for an unknown URL', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final image = await harness.cache.image(url: harness.server.url('/a.png'));

    // Act
    final known = harness.cache.peek(harness.server.url('/a.png'));
    final unknown = harness.cache.peek(harness.server.url('/b.png'));

    // Assert
    expect(known, image);
    expect(unknown, isNull);
  });

  test('peek gives nothing for an expired image', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    await withClock(Clock.fixed(_start), () => harness.cache.image(url: url, ttl: const Duration(hours: 1)));

    // Act
    final peeked = withClock(Clock.fixed(_start.add(const Duration(hours: 2))), () => harness.cache.peek(url));

    // Assert
    expect(peeked, isNull);
  });

  test('the progress of a download is given after each chunk', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final big = Uint8List.fromList([...png, ...List.filled(400000, 0)]);
    harness.server.route(
      path: '/big.png',
      route: (request) async {
        request.response.contentLength = big.length;
        for (var at = 0; at < big.length; at += 50000) {
          request.response.add(big.sublist(at, at + 50000 > big.length ? big.length : at + 50000));
          await request.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        await request.response.close();
      },
    );
    final url = harness.server.url('/big.png');
    final progress = <DownloadProgress>[];
    final asking = harness.cache.image(url: url);
    await eventually(condition: () => harness.fileNames.isNotEmpty);

    // Act
    final subscription = harness.cache.progressOf(url).listen(progress.add);
    await asking;
    await subscription.cancel();

    // Assert
    expect(progress, isNotEmpty);
    expect(progress.last.receivedBytes, big.length);
    expect(progress.last.fraction, 1);
    expect(harness.cache.progressOf(url), emitsDone);
  });

  test('remove deletes one image and clear deletes them all', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server
      ..serveBytes(path: '/a.png', bytes: png)
      ..serveBytes(path: '/b.png', bytes: png);
    await harness.cache.image(url: harness.server.url('/a.png'));
    await harness.cache.image(url: harness.server.url('/b.png'));

    // Act
    await harness.cache.remove(harness.server.url('/a.png'));
    final afterRemove = harness.entries.count();
    await harness.cache.clear();

    // Assert
    expect(afterRemove, 1);
    expect(harness.entries.count(), 0);
    expect(harness.fileNames, isEmpty);
  });

  test('the blurhash the server sends is kept in place of computing one', () async {
    // Arrange
    const sent = 'LEHV6nWB2yk8pyo0adR*.7kCMdnj';
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(blurHashHeader: 'X-Blurhash'));
    harness.server.serveBytes(path: '/a.png', bytes: png, headers: const {'x-blurhash': sent});

    // Act
    final image = await harness.cache.image(url: harness.server.url('/a.png'));

    // Assert
    expect(image.blurHash, const BlurHash(sent));
  });

  test('the blurhash of the caller wins over the one of the server', () async {
    // Arrange
    const given = BlurHash('L~TSUA~qfQ~q~q%MfQ%MfQfQfQfQ');
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(blurHashHeader: 'X-Blurhash'));
    harness.server.serveBytes(
      path: '/a.png',
      bytes: png,
      headers: const {'x-blurhash': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
    );

    // Act
    final image = await harness.cache.image(url: harness.server.url('/a.png'), blurHash: given);

    // Assert
    expect(image.blurHash, given);
  });

  test('a URL that is not http is refused', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final asking = harness.cache.image(url: Uri.parse('ftp://example.com/a.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.invalidUrl));
  });

  test('a time to live of zero is refused', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final asking = harness.cache.image(url: harness.server.url('/a.png'), ttl: Duration.zero);

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.invalidOptions));
  });

  test('the instance is not there before initialize', () {
    // Act
    NetworkImageCache read() => NetworkImageCache.instance;

    // Assert
    expect(read, _failsWith(NetworkImageErrorCode.notInitialized));
    expect(NetworkImageCache.isInitialized.value, isFalse);
  });

  test('isInitialized follows one start and one dispose', () async {
    // Arrange
    final seen = <bool>[];
    final subscription = NetworkImageCache.isInitialized.stream.listen(seen.add);
    await CacheHarness.start();
    final isInitializedWhileStarted = NetworkImageCache.isInitialized.value;

    // Act
    await NetworkImageCache.dispose();
    await pumpEventQueue();
    await subscription.cancel();

    // Assert
    expect(isInitializedWhileStarted, isTrue);
    expect(NetworkImageCache.isInitialized.value, isFalse);
    expect(seen, [false, true, false]);
  });

  test('dispose stops the downloads and their callers are cancelled', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/slow.png',
      route: (request) async {
        await Future<void>.delayed(const Duration(seconds: 3));
      },
    );
    final asking = harness.cache.image(url: harness.server.url('/slow.png'));
    await eventually(condition: () => harness.server.requests.isNotEmpty);

    // Act
    await NetworkImageCache.dispose();

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.cancelled));
  });
}
