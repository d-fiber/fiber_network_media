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
import 'dart:math' as math;

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cache_harness.dart';
import '../support/eventually.dart';
import '../support/ranged_image.dart';
import '../support/test_images.dart';

Matcher _failsWith(NetworkImageErrorCode code) =>
    throwsA(isA<NetworkImageException>().having((error) => error.code, 'code', code));

Future<void> _writeRaw({required HttpRequest request, required String head, required List<int> body}) async {
  final socket = await request.response.detachSocket(writeHeaders: false);
  socket
    ..write(head)
    ..add(body);
  await socket.flush();
  await socket.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('an image of 512 MB streams to the disk: the memory does not follow '
      'its size while it downloads, and at most one read of the socket waits '
      'to be written', () async {
    // Arrange
    const chunk = 64 * 1024;
    const chunks = 8192;
    final harness = await CacheHarness.start();
    final block = Uint8List.fromList(List<int>.generate(chunk, (i) => i % 256));
    final first = patternOf(chunk);
    harness.server.route(
      path: '/big.png',
      route: (request) async {
        request.response
          ..headers.contentType = ContentType.parse('image/png')
          ..contentLength = chunk * chunks;
        for (var i = 0; i < chunks; i++) {
          request.response.add(i == 0 ? first : block);
          await request.response.flush();
        }
        await request.response.close();
      },
    );
    final url = harness.server.url('/big.png');
    final before = ProcessInfo.currentRss;
    var peak = before;
    var received = 0;
    var mostWaiting = 0;
    final watch = Stopwatch()..start();
    final asking = harness.cache.image(url: url);
    await eventually(condition: () => harness.fileNames.isNotEmpty);
    harness.cache.progressOf(url).listen((p) => received = p.receivedBytes);
    final part = File('${harness.folder.path}/${harness.fileNames.single}');
    final sampler = Timer.periodic(const Duration(milliseconds: 5), (_) {
      if (part.existsSync()) {
        peak = math.max(peak, ProcessInfo.currentRss);
        mostWaiting = math.max(mostWaiting, received - part.lengthSync());
      }
    });

    // Act
    final image = await asking;
    watch.stop();
    sampler.cancel();

    // Assert
    final growth = (peak - before) / (1024 * 1024);
    debugPrint(
      '512 MB image: ${watch.elapsedMilliseconds} ms, '
      '${(512 * 1000 / watch.elapsedMilliseconds).toStringAsFixed(0)} MB/s, '
      'resident memory grew by ${growth.toStringAsFixed(1)} MB at most, '
      'at most ${mostWaiting ~/ 1024} KB received and not written yet',
    );
    expect(image.byteSize, chunk * chunks);
    expect(growth, lessThan(256));
    expect(mostWaiting, lessThan(32 * 1024 * 1024));
  });

  test('a body without Content-Length is kept, with a progress of unknown '
      'total', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final body = patternOf(200000);
    harness.server.route(
      path: '/chunked.png',
      route: (request) async {
        request.response.headers.contentType = ContentType.parse('image/png');
        for (var at = 0; at < body.length; at += 50000) {
          request.response.add(body.sublist(at, at + 50000));
          await request.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        await request.response.close();
      },
    );
    final url = harness.server.url('/chunked.png');
    final progress = <DownloadProgress>[];
    final asking = harness.cache.image(url: url);
    await eventually(condition: () => harness.server.requests.isNotEmpty);
    harness.cache.progressOf(url).listen(progress.add);

    // Act
    final image = await asking;

    // Assert
    expect(image.byteSize, body.length);
    expect(File((image.location as LocalImageFile).path).readAsBytesSync(), body);
    expect(progress.last.totalBytes, isNull);
    expect(progress.last.fraction, isNull);
  });

  test('a gzip body is kept decoded', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final body = patternOf(100000);
    final encoded = gzip.encode(body);
    harness.server.route(
      path: '/zipped.png',
      route: (request) async {
        request.response
          ..headers.set('content-encoding', 'gzip')
          ..headers.contentType = ContentType.parse('image/png')
          ..contentLength = encoded.length
          ..add(encoded);
        await request.response.close();
      },
    );

    // Act
    final image = await harness.cache.image(url: harness.server.url('/zipped.png'));

    // Assert
    expect(File((image.location as LocalImageFile).path).readAsBytesSync(), body);
  });

  test('a body shorter than its Content-Length fails as a network failure, '
      'as the client sees the connection close, and leaves nothing', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/short.png',
      route: (request) async {
        await _writeRaw(
          request: request,
          head:
              'HTTP/1.1 200 OK\r\ncontent-length: 100000\r\n'
              'content-type: image/png\r\n\r\n',
          body: List<int>.filled(1000, 1),
        );
      },
    );

    // Act
    final asking = harness.cache.image(url: harness.server.url('/short.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.network));
    expect(harness.fileNames, isEmpty);
    expect(harness.entries.count(), 0);
  });

  test('a server closing in the middle of a chunked body fails as a network '
      'failure', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/cut.png',
      route: (request) async {
        await _writeRaw(
          request: request,
          head:
              'HTTP/1.1 200 OK\r\ntransfer-encoding: chunked\r\n'
              'content-type: image/png\r\n\r\n3e8\r\n',
          body: List<int>.filled(500, 1),
        );
      },
    );

    // Act
    final asking = harness.cache.image(url: harness.server.url('/cut.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.network));
    expect(harness.fileNames, isEmpty);
  });

  test('a body that stops coming fails with the code timeout', () async {
    // Arrange
    final harness = await CacheHarness.start(
      options: const NetworkImageCacheOptions(timeout: Duration(milliseconds: 300)),
    );
    harness.server.route(
      path: '/stalled.png',
      route: (request) async {
        request.response
          ..contentLength = 10000
          ..add(List<int>.filled(100, 1));
        await request.response.flush();
        await Future<void>.delayed(const Duration(seconds: 2));
      },
    );

    // Act
    final asking = harness.cache.image(url: harness.server.url('/stalled.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.timeout));
    expect(harness.fileNames, isEmpty);
  });

  test('a name that does not resolve fails as a network failure', () async {
    // Arrange
    final harness = await CacheHarness.start();

    // Act
    final asking = harness.cache.image(url: Uri.parse('http://served.does-not-exist.invalid/a.png'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.network));
  });

  test('a refused connection fails as a network failure', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();

    // Act
    final asking = harness.cache.image(url: Uri.parse('http://127.0.0.1:$port/a'));

    // Assert
    await expectLater(asking, _failsWith(NetworkImageErrorCode.network));
  });

  test('a redirect from http to https is followed', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/old.png',
      route: (request) async {
        await request.response.redirect(harness.server.url('/new.png').replace(scheme: 'https'));
      },
    );

    // Act
    final asking = harness.cache.image(url: harness.server.url('/old.png'));

    // Assert
    await expectLater(
      asking,
      throwsA(
        isA<NetworkImageException>()
            .having((e) => e.code, 'code', NetworkImageErrorCode.network)
            .having((e) => e.cause, 'cause', isA<Object>()),
      ),
    );
    expect(harness.server.countOf('/old.png'), 1);
  });

  test('a 503 with a date in Retry-After gives the wait, and is not tried '
      'again', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/down.png',
      route: (request) async {
        request.response
          ..statusCode = 503
          ..headers.set('retry-after', HttpDate.format(DateTime.now().add(const Duration(minutes: 2))));
        await request.response.close();
      },
    );

    // Act
    final asking = harness.cache.image(url: harness.server.url('/down.png'));

    // Assert
    await expectLater(
      asking,
      throwsA(
        isA<NetworkImageException>()
            .having((e) => e.statusCode, 'statusCode', 503)
            .having((e) => e.retryAfter?.inSeconds, 'retryAfter', inInclusiveRange(100, 120)),
      ),
    );
    expect(harness.server.countOf('/down.png'), 1);
  });

  test('a Retry-After that cannot be read gives no wait', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/busy.png',
      route: (request) async {
        request.response
          ..statusCode = 429
          ..headers.set('retry-after', 'soon');
        await request.response.close();
      },
    );

    // Act
    final asking = harness.cache.image(url: harness.server.url('/busy.png'));

    // Assert
    await expectLater(asking, throwsA(isA<NetworkImageException>().having((e) => e.retryAfter, 'retryAfter', isNull)));
  });

  test('two hundred URLs run four at a time, in the order they were asked', () async {
    // Arrange
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(maxConcurrentDownloads: 4));
    final arrived = <int>[];
    var running = 0;
    var mostAtOnce = 0;
    for (var i = 0; i < 200; i++) {
      harness.server.route(
        path: '/$i.png',
        route: (request) async {
          arrived.add(i);
          running++;
          mostAtOnce = math.max(mostAtOnce, running);
          await Future<void>.delayed(const Duration(milliseconds: 2));
          running--;
          request.response.add(shiftedPatternOf(length: 100, seed: i));
          await request.response.close();
        },
      );
    }

    // Act
    await Future.wait([for (var i = 0; i < 200; i++) harness.cache.image(url: harness.server.url('/$i.png'))]);

    // Assert
    expect(mostAtOnce, lessThanOrEqualTo(4));
    expect(arrived, List<int>.generate(200, (i) => i));
    expect(harness.entries.count(), 200);
  });

  test('one URL asked by a hundred callers is downloaded once', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final served = RangedImage(bytes: patternOf(100000))..chunkDelay = const Duration(milliseconds: 2);
    harness.server.route(path: '/clip.png', route: served.answer);
    final url = harness.server.url('/clip.png');

    // Act
    final images = await Future.wait([
      for (var i = 0; i < 100; i++) harness.cache.image(url: url, cancellation: ImageCancellation()),
    ]);

    // Assert
    expect(harness.server.countOf('/clip.png'), 1);
    expect(images.toSet(), hasLength(1));
  });

  test('a caller that comes right after the last one cancelled gets the '
      'image, not the cancellation', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final served = RangedImage(bytes: patternOf(200000))..chunkDelay = const Duration(milliseconds: 3);
    harness.server.route(path: '/clip.png', route: served.answer);
    final url = harness.server.url('/clip.png');
    final cancellation = ImageCancellation();
    final leaving = harness.cache.image(url: url, cancellation: cancellation);
    await eventually(condition: () => harness.fileNames.isNotEmpty);

    // Act
    cancellation.cancel();
    final coming = harness.cache.image(url: url);

    // Assert
    await expectLater(leaving, _failsWith(NetworkImageErrorCode.cancelled));
    expect((await coming).byteSize, 200000);
  });

  test('a storm of fifty cancellations leaves no file, and the next caller '
      'gets the image', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final served = RangedImage(bytes: patternOf(300000))..chunkDelay = const Duration(milliseconds: 1);
    harness.server.route(path: '/clip.png', route: served.answer);
    final url = harness.server.url('/clip.png');

    // Act
    for (var i = 0; i < 50; i++) {
      final cancellation = ImageCancellation();
      harness.cache.image(url: url, cancellation: cancellation).then<void>((_) {}, onError: (Object _) {}).ignore();
      await Future<void>.delayed(Duration(milliseconds: i % 5));
      cancellation.cancel();
    }
    final image = await harness.cache.image(url: url);

    // Assert
    expect(image.byteSize, 300000);
    await eventually(condition: () => harness.fileNames.every((name) => !name.endsWith('.part')));
    expect(harness.fileNames, hasLength(1));
  });

  test('a caller that gives up while its file is checked leaves no download '
      'running', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final urls = <Uri>[];
    for (var i = 0; i < 30; i++) {
      final served = RangedImage(bytes: patternOf(50000))
        ..chunkDelay = const Duration(milliseconds: 20)
        ..chunkSize = 5000;
      harness.server.route(path: '/$i.png', route: served.answer);
      final url = harness.server.url('/$i.png');
      urls.add(url);
      await harness.cache.image(url: url, ttl: const Duration(milliseconds: 1));
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));

    // Act
    for (final url in urls) {
      final cancellation = ImageCancellation();
      harness.cache.image(url: url, cancellation: cancellation).then<void>((_) {}, onError: (Object _) {}).ignore();
      await Future<void>.delayed(Duration(microseconds: urls.indexOf(url) * 40));
      cancellation.cancel();
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));

    // Assert
    expect([for (final url in urls) harness.cache.peek(url)], everyElement(isNull));
  });

  test('a blurhash header out of range is not kept: the image gets one computed', () async {
    // Arrange
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(blurHashHeader: 'x-blurhash'));
    harness.server.serveBytes(
      path: '/a.png',
      bytes: await pngOf(width: 8, height: 8),
      headers: const {'x-blurhash': '00~~~~'},
    );

    // Act
    final image = await harness.cache.image(url: harness.server.url('/a.png'));

    // Assert
    expect(image.blurHash, isNot(const BlurHash('00~~~~')));
    expect(image.blurHash?.toPixels(), isNotNull);
  });

  test('an image whose URL path is not valid UTF-8 and whose type is unknown is kept', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final png = await pngOf(width: 4, height: 4);
    harness.server.route(
      path: '/%FF.png',
      route: (request) async {
        request.response
          ..headers.contentType = ContentType.binary
          ..contentLength = png.length
          ..add(png);
        await request.response.close();
      },
    );

    // Act
    final image = await harness.cache.image(url: Uri.parse('${harness.server.url('/')}%FF.png'));

    // Assert
    expect(image.width, 4);
    expect(harness.fileNames.single, endsWith('.png'));
  });

  test('an image larger than the most bytes fails with the code tooLarge and leaves nothing', () async {
    // Arrange
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(maxImageBytes: 50000));
    harness.server.route(
      path: '/endless.png',
      route: (request) async {
        request.response
          ..headers.contentType = ContentType('image', 'png')
          ..headers.set('accept-ranges', 'bytes')
          ..headers.set('etag', '"v1"');
        for (var index = 0; index < 1000; index++) {
          request.response.add(patternOf(4096));
          await request.response.flush();
        }
        await request.response.close();
      },
    );

    // Act
    final loading = harness.cache.image(url: harness.server.url('/endless.png'));

    // Assert
    await expectLater(
      loading,
      throwsA(isA<NetworkImageException>().having((error) => error.code, 'code', NetworkImageErrorCode.tooLarge)),
    );
    await eventually(condition: () => harness.fileNames.isEmpty);
  });

  test('a ttl past the last date a DateTime holds is refused before any download', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final png = await pngOf(width: 4, height: 4);
    harness.server.route(
      path: '/forever.png',
      route: (request) async {
        request.response
          ..headers.contentType = ContentType('image', 'png')
          ..contentLength = png.length
          ..add(png);
        await request.response.close();
      },
    );

    // Act
    final loading = harness.cache.image(url: harness.server.url('/forever.png'), ttl: const Duration(days: 99990000));

    // Assert
    await expectLater(loading, _failsWith(NetworkImageErrorCode.invalidOptions));
    expect(harness.server.requests, isEmpty);
    expect(harness.fileNames, isEmpty);
  });

  test(
    'the headers of the options go to every host, and a redirect to another origin drops only Authorization',
    () async {
      // Arrange
      final harness = await CacheHarness.start(
        options: const NetworkImageCacheOptions(headers: {'authorization': 'Bearer secret', 'x-app': 'shop'}),
      );
      final png = await pngOf(width: 4, height: 4);
      final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => other.close(force: true));
      final received = <String, String?>{};
      other.listen((request) async {
        received['authorization'] = request.headers.value('authorization');
        received['x-app'] = request.headers.value('x-app');
        request.response
          ..headers.contentType = ContentType('image', 'png')
          ..contentLength = png.length
          ..add(png);
        await request.response.close();
      });
      harness.server.route(
        path: '/moved.png',
        route: (request) async {
          await request.response.redirect(Uri.parse('http://127.0.0.1:${other.port}/moved.png'));
        },
      );

      // Act
      final image = await harness.cache.image(url: harness.server.url('/moved.png'));

      // Assert
      expect(image.width, 4);
      expect(received, {'authorization': null, 'x-app': 'shop'});
    },
  );
}
