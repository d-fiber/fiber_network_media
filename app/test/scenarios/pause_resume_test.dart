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
import 'dart:typed_data';

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cache_harness.dart';
import '../support/eventually.dart';
import '../support/ranged_image.dart';

const int _size = 640 * 1024;

final class _Download {
  final CacheHarness harness;
  final RangedImage served;
  late final ImageDownloadController controller = () {
    final controller = ImageDownloadController(url: harness.server.url('/clip.png'));
    addTearDown(controller.dispose);
    return controller;
  }();

  _Download._({required this.harness, required this.served});

  static Future<_Download> start({int size = _size}) async {
    final harness = await CacheHarness.start();
    final served = RangedImage(bytes: patternOf(size))..chunkDelay = const Duration(milliseconds: 4);
    harness.server.route(path: '/clip.png', route: served.answer);
    return _Download._(harness: harness, served: served);
  }

  List<String> get partNames => [
    for (final name in harness.fileNames)
      if (name.endsWith('.part')) name,
  ];

  File get partFile => File('${harness.folder.path}/${partNames.single}');

  Future<void> pauseAfter(int bytes) async {
    controller.start();
    await eventually(condition: () => (controller.progress?.receivedBytes ?? 0) >= bytes);
    controller.pause();
    await eventually(condition: () => partNames.isNotEmpty);
    await pumpEventQueue();
  }

  Future<Uint8List> resumeToEnd() async {
    controller.resume();
    await eventually(
      condition: () => controller.value is ImageDownloadCompleted || controller.value is ImageDownloadFailed,
    );
    final state = controller.value;
    if (state is! ImageDownloadCompleted) {
      throw StateError('The download ended as $state.');
    }
    return File((state.image.location as LocalImageFile).path).readAsBytesSync();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a resume asks for the rest with Range and If-Range, and the file is '
      'the same bytes', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);
    final kept = download.partFile.lengthSync();

    // Act
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.ranges, [null, 'bytes=$kept-']);
    expect(download.served.ifRanges.last, '"v1"');
    expect(download.served.statuses, [200, 206]);
    expect(download.served.bytesSent, lessThan(_size + kept));
  });

  test('the progress of a resume starts where the pause left it', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 2);
    final paused = download.controller.progress?.receivedBytes ?? 0;
    final seen = <int>[];
    download.controller.addListener(() {
      if (download.controller.progress case final progress?) {
        seen.add(progress.receivedBytes);
      }
    });

    // Act
    await download.resumeToEnd();

    // Assert
    expect(seen.first, greaterThanOrEqualTo(paused));
    expect(seen, orderedEquals([...seen]..sort()));
    expect(seen.last, _size);
  });

  test('a server that ignores Range sends the whole image, written from the '
      'first byte', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);
    download.served.isHonoringRange = false;

    // Act
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.statuses, [200, 200]);
  });

  test('an image changed between the pause and the resume is downloaded '
      'again whole', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);
    download.served
      ..bytes = shiftedPatternOf(length: _size, seed: 7)
      ..etag = '"v2"';

    // Act
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, shiftedPatternOf(length: _size, seed: 7));
    expect(download.served.statuses.last, 200);
  });

  test('a 206 of another version is refused and the image asked again '
      'whole', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);
    download.served
      ..bytes = shiftedPatternOf(length: _size, seed: 9)
      ..etag = '"v2"'
      ..isCheckingIfRange = false;

    // Act
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, shiftedPatternOf(length: _size, seed: 9));
    expect(download.served.statuses, [200, 206, 200]);
    expect(download.served.ranges.last, isNull);
  });

  test('If-Range sends the Last-Modified when the ETag is weak', () async {
    // Arrange
    final download = await _Download.start();
    download.served
      ..etag = 'W/"v1"'
      ..lastModified = 'Mon, 02 Nov 2026 10:00:00 GMT';
    await download.pauseAfter(_size ~/ 3);

    // Act
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.ifRanges.last, 'Mon, 02 Nov 2026 10:00:00 GMT');
    expect(download.served.statuses.last, 206);
  });

  test('an image with only a weak ETag keeps no byte when paused', () async {
    // Arrange
    final download = await _Download.start();
    download.served.etag = 'W/"v1"';
    download.controller.start();
    await eventually(condition: () => (download.controller.progress?.receivedBytes ?? 0) > _size ~/ 3);

    // Act
    download.controller.pause();
    await eventually(condition: () => download.harness.fileNames.isEmpty);
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.ranges, [null, null]);
  });

  test('a server without Accept-Ranges keeps no byte, and the resume starts '
      'over', () async {
    // Arrange
    final download = await _Download.start();
    download.served.isRangeAccepted = false;
    download.controller.start();
    await eventually(condition: () => (download.controller.progress?.receivedBytes ?? 0) > _size ~/ 3);

    // Act
    download.controller.pause();
    await eventually(condition: () => download.harness.fileNames.isEmpty);
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.ranges, [null, null]);
  });

  test('a partial file cut short is dropped and the resume starts over', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);
    download.partFile.writeAsBytesSync([1, 2, 3]);

    // Act
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.ranges.last, isNull);
  });

  test('a partial file deleted is not resumed', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);
    download.partFile.deleteSync();

    // Act
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.ranges.last, isNull);
  });

  test('a 416 to the resume asks for the whole image again', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);
    download.served
      ..bytes = shiftedPatternOf(length: 1000, seed: 3)
      ..isCheckingIfRange = false;

    // Act
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, shiftedPatternOf(length: 1000, seed: 3));
    expect(download.served.statuses, [200, 416, 200]);
  });

  test('a very slow server paused and resumed three times gives the same '
      'bytes', () async {
    // Arrange
    final download = await _Download.start(size: 256 * 1024);
    download.served
      ..chunkSize = 4096
      ..chunkDelay = const Duration(milliseconds: 6);

    // Act
    for (final at in [40000, 100000, 180000]) {
      download.controller.start();
      await eventually(condition: () => (download.controller.progress?.receivedBytes ?? 0) >= at);
      download.controller.pause();
      await eventually(condition: () => download.partNames.isNotEmpty);
      await pumpEventQueue();
    }
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(256 * 1024));
    expect(download.served.statuses, [200, 206, 206, 206]);
    expect(download.served.bytesSent, lessThan(256 * 1024 * 3 ~/ 2));
  });

  test('a pause while the server has not answered yet keeps nothing, and '
      'the resume asks for the whole image', () async {
    // Arrange
    final download = await _Download.start();
    download.served.headerDelay = const Duration(milliseconds: 300);
    download.controller.start();
    await eventually(condition: () => download.harness.server.requests.isNotEmpty);

    // Act
    download.controller.pause();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    download.served.headerDelay = Duration.zero;
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.ranges.last, isNull);
  });

  test('a compressed answer keeps no byte when paused', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final random = math.Random(1);
    final encoded = gzip.encode([for (var i = 0; i < _size; i++) random.nextInt(256)]);
    harness.server.route(
      path: '/clip.png',
      route: (request) async {
        request.response
          ..headers.set('etag', '"v1"')
          ..headers.set('accept-ranges', 'bytes')
          ..headers.set('content-encoding', 'gzip')
          ..contentLength = encoded.length;
        for (var at = 0; at < encoded.length; at += 4096) {
          await Future<void>.delayed(const Duration(milliseconds: 4));
          request.response.add(encoded.sublist(at, at + 4096 > encoded.length ? encoded.length : at + 4096));
          await request.response.flush();
        }
        await request.response.close();
      },
    );
    final controller = ImageDownloadController(url: harness.server.url('/clip.png'));
    addTearDown(controller.dispose);
    controller.start();
    await eventually(condition: () => (controller.progress?.receivedBytes ?? 0) > 50000);

    // Act
    controller.pause();

    // Assert
    await eventually(condition: () => harness.fileNames.isEmpty);
    expect(controller.value, isA<ImageDownloadPaused>());
  });

  test('remove deletes the bytes of a paused download', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);

    // Act
    await download.harness.cache.remove(download.harness.server.url('/clip.png'));
    final bytes = await download.resumeToEnd();

    // Assert
    expect(bytes, patternOf(_size));
    expect(download.served.ranges.last, isNull);
  });

  test('remove called at once after a pause deletes the bytes the pause '
      'keeps', () async {
    // Arrange
    final download = await _Download.start();
    download.controller.start();
    await eventually(condition: () => (download.controller.progress?.receivedBytes ?? 0) >= _size ~/ 3);
    download.controller.pause();

    // Act
    await download.harness.cache.remove(download.harness.server.url('/clip.png'));

    // Assert
    expect(download.partNames, isEmpty);
    final bytes = await download.resumeToEnd();
    expect(bytes, patternOf(_size));
    expect(download.served.ranges, [null, null]);
  });

  test('the bytes of a pause are deleted at the next launch', () async {
    // Arrange
    final download = await _Download.start();
    await download.pauseAfter(_size ~/ 3);

    // Act
    await download.harness.restart();
    download.harness.cache.peek(download.harness.server.url('/clip.png'));

    // Assert
    await eventually(condition: () => download.partNames.isEmpty);
  });

  test('a resume answered with a 206 that stops before the end downloads the whole image again', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final bytes = patternOf(64 * 1024);
    var isFirst = true;
    harness.server.route(
      path: '/short.png',
      route: (request) async {
        final response = request.response
          ..headers.set('etag', '"v1"')
          ..headers.set('accept-ranges', 'bytes')
          ..headers.contentType = ContentType('image', 'png');
        final range = request.headers.value('range');
        if (range != null) {
          final start = int.parse(range.substring('bytes='.length, range.length - 1));
          response
            ..statusCode = 206
            ..headers.set('content-range', 'bytes $start-${start + 9}/${bytes.length}')
            ..contentLength = 10
            ..add(bytes.sublist(start, start + 10));
          await response.close();
          return;
        }
        response.contentLength = bytes.length;
        final isStalled = isFirst;
        isFirst = false;
        for (var at = 0; at < bytes.length && (!isStalled || at < bytes.length ~/ 2); at += 1024) {
          await Future<void>.delayed(const Duration(milliseconds: 4));
          response.add(bytes.sublist(at, at + 1024));
          await response.flush();
        }
        if (isStalled) {
          await Completer<void>().future;
        }
        await response.close();
      },
    );
    final controller = ImageDownloadController(url: harness.server.url('/short.png'));
    addTearDown(controller.dispose);
    controller.start();
    await eventually(condition: () => (controller.progress?.receivedBytes ?? 0) >= bytes.length ~/ 4);
    controller.pause();

    // Act
    controller.resume();
    await eventually(
      condition: () => controller.value is ImageDownloadCompleted || controller.value is ImageDownloadFailed,
    );

    // Assert
    final state = controller.value;
    expect(state, isA<ImageDownloadCompleted>());
    final image = (state as ImageDownloadCompleted).image;
    expect(image.byteSize, bytes.length);
    expect(File((image.location as LocalImageFile).path).readAsBytesSync(), bytes);
  });
}
