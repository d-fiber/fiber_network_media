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
import '../support/state_log.dart';

const int _size = 512 * 1024;

Future<CacheHarness> _slowImage({
  String path = '/clip.png',
  Duration chunkDelay = const Duration(milliseconds: 5),
}) async {
  final harness = await CacheHarness.start();
  final served = RangedImage(bytes: patternOf(_size))..chunkDelay = chunkDelay;
  harness.server.route(path: path, route: served.answer);
  return harness;
}

ImageDownloadController _controllerOf({required CacheHarness harness, required String path}) {
  final controller = ImageDownloadController(url: harness.server.url(path));
  addTearDown(controller.dispose);
  return controller;
}

/// The files of a folder whose deletions of partial files wait for
/// [releaseDeletions], so that a test chooses when they land, and that
/// calls [onWriteFailed] when a download stops writing.
final class _GatedPartDeletions implements ImageStorage {
  final FileImageStorage _files;
  final Completer<void> _deletions = Completer<void>();
  VoidCallback? onWriteFailed;

  _GatedPartDeletions(Directory folder) : _files = FileImageStorage(() async => folder);

  void releaseDeletions() => _deletions.complete();

  @override
  ImagePart part(MediaFileName fileName) => ImagePart(() async {
    await _deletions.future;
    await _files.part(fileName).delete();
  });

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
  }) async {
    try {
      return await _files.write(fileName: fileName, url: url, bytes: bytes, offset: offset);
    } on Object {
      onWriteFailed?.call();
      rethrow;
    }
  }

  @override
  Future<int?> partSizeOf(MediaFileName fileName) => _files.partSizeOf(fileName);

  @override
  Future<ui.ImmutableBuffer> read(ImageLocation location) => _files.read(location);

  @override
  Future<void> delete(List<MediaFileName> fileNames) => _files.delete(fileNames);

  @override
  Future<List<MediaFileName>> fileNames() => _files.fileNames();
}

Future<_GatedPartDeletions> _restartGated(CacheHarness harness) async {
  await NetworkImageCache.dispose();
  final storage = _GatedPartDeletions(harness.folder);
  NetworkImageCache.startWith(
    options: const NetworkImageCacheOptions(),
    environment: CacheEnvironment(
      client: harness.client,
      isOwningClient: false,
      storage: (_) => storage,
      encode: blurHashInBackground,
      entriesFactory: entriesInMemory,
    ),
  );
  return storage;
}

/// Calls [then] once [steps] microtasks ran, to place a call at an exact
/// point of the work of the cache.
Future<void> _afterMicrotasks({required int steps, required void Function() then}) async {
  for (var step = 0; step < steps; step++) {
    await Future<void>.microtask(() {});
  }
  then();
}

Future<void> _untilRunning(ImageDownloadController controller) =>
    eventually(condition: () => (controller.progress?.receivedBytes ?? 0) > _size ~/ 8);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a download goes idle, queued, running, then completed, each change '
      'notified once', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png');
    final log = StateLog(controller);

    // Act
    final isStarted = controller.start();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    expect(isStarted, isTrue);
    expect(log.kinds, [ImageDownloadQueued, ImageDownloadRunning, ImageDownloadCompleted]);
    for (var i = 1; i < log.states.length; i++) {
      expect(log.states[i], isNot(log.states[i - 1]));
    }
    final last = log.states[log.states.length - 2] as ImageDownloadRunning;
    expect(last.progress.receivedBytes, _size);
    expect(last.progress.fraction, 1);
  });

  test('the stream gives the state now, then what the listeners got', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png');
    final log = StateLog(controller);
    final streamed = <ImageDownloadState>[];
    controller.stream.listen(streamed.add);

    // Act
    controller.start();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);
    await pumpEventQueue();

    // Assert
    expect(streamed, [const ImageDownloadIdle(), ...log.states]);
  });

  test('a listener that comes late gets the state now first', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png');
    controller.start();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Act
    final first = await controller.stream.first;

    // Assert
    expect(first, controller.value);
  });

  test('the stream ends when the controller is disposed', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png');
    final done = Completer<void>();
    final streamed = <ImageDownloadState>[];
    controller.stream.listen(streamed.add, onDone: done.complete);
    await pumpEventQueue();

    // Act
    controller.dispose();
    await done.future;

    // Assert
    expect(streamed, [const ImageDownloadIdle()]);
  });

  test('an image kept on the device completes without a request', () async {
    // Arrange
    final harness = await _slowImage(chunkDelay: Duration.zero);
    await harness.cache.image(url: harness.server.url('/clip.png'));
    final controller = _controllerOf(harness: harness, path: '/clip.png');
    final log = StateLog(controller);

    // Act
    controller.start();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    expect(log.kinds, [ImageDownloadQueued, ImageDownloadCompleted]);
    expect(harness.server.countOf('/clip.png'), 1);
  });

  test('every call that does not apply returns false and changes nothing '
      'while idle', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png');
    final log = StateLog(controller);

    // Act
    final calls = [controller.pause(), controller.resume(), controller.cancel(), controller.retry()];

    // Assert
    expect(calls, [false, false, false, false]);
    expect(log.states, isEmpty);
    expect(controller.value, const ImageDownloadIdle());
    expect(harness.server.requests, isEmpty);
  });

  test('every call that does not apply returns false once completed', () async {
    // Arrange
    final harness = await _slowImage(chunkDelay: Duration.zero);
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);
    final log = StateLog(controller);

    // Act
    final calls = [
      controller.start(),
      controller.pause(),
      controller.resume(),
      controller.cancel(),
      controller.retry(),
    ];

    // Assert
    expect(calls, everyElement(isFalse));
    expect(log.states, isEmpty);
  });

  test('a running download refuses start, resume and retry', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(controller);

    // Act
    final calls = [controller.start(), controller.resume(), controller.retry()];

    // Assert
    expect(calls, [false, false, false]);
    expect(controller.value, isA<ImageDownloadRunning>());
    expect(harness.server.countOf('/clip.png'), 1);
  });

  test('a paused download refuses pause and retry, and start resumes it', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(controller);
    controller.pause();

    // Act
    final refused = [controller.pause(), controller.retry()];
    final isResumed = controller.start();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    expect(refused, [false, false]);
    expect(isResumed, isTrue);
  });

  test('a pause keeps the progress reached', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(controller);
    final reached = controller.progress;

    // Act
    final isPaused = controller.pause();

    // Assert
    expect(isPaused, isTrue);
    expect(controller.value, ImageDownloadPaused(reached!));
    expect(controller.progress, reached);
  });

  test('a pause while queued keeps no byte and sends no request', () async {
    // Arrange
    final harness = await CacheHarness.start(options: const NetworkImageCacheOptions(maxConcurrentDownloads: 1));
    final busy = RangedImage(bytes: patternOf(_size))..chunkDelay = const Duration(milliseconds: 5);
    harness.server
      ..route(path: '/busy.png', route: busy.answer)
      ..route(
        path: '/clip.png',
        route: RangedImage(bytes: patternOf(_size)).answer,
      );
    final blocker = _controllerOf(harness: harness, path: '/busy.png')..start();
    await _untilRunning(blocker);
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await pumpEventQueue();

    // Act
    final isPaused = controller.pause();
    await eventually(condition: () => blocker.value is ImageDownloadCompleted);
    await pumpEventQueue();

    // Assert
    expect(isPaused, isTrue);
    expect(controller.value, const ImageDownloadPaused(DownloadProgress(receivedBytes: 0, totalBytes: null)));
    expect(harness.server.countOf('/clip.png'), 0);
  });

  test('a cancel stops the download, deletes its bytes, and retry starts '
      'again from the first byte', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(controller);

    // Act
    final isCancelled = controller.cancel();
    await eventually(condition: () => harness.fileNames.isEmpty);
    final isRetried = controller.retry();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    expect(isCancelled, isTrue);
    expect(isRetried, isTrue);
    expect(harness.server.requests.last.headers['range'], isNull);
  });

  test('a cancel while paused deletes the bytes kept', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(controller);
    controller.pause();
    await eventually(condition: () => harness.fileNames.any((n) => n.endsWith('.part')));

    // Act
    final isCancelled = controller.cancel();

    // Assert
    expect(isCancelled, isTrue);
    expect(controller.value, const ImageDownloadCancelled());
    await eventually(condition: () => harness.fileNames.isEmpty);
  });

  test('a failure gives its error, and retry downloads once the server '
      'answers', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await eventually(condition: () => controller.value is ImageDownloadFailed);
    final failure = controller.value as ImageDownloadFailed;
    harness.server.route(
      path: '/clip.png',
      route: RangedImage(bytes: patternOf(1000)).answer,
    );

    // Act
    final isRetried = controller.retry();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    expect(failure.error.code, NetworkImageErrorCode.httpStatus);
    expect(failure.error.statusCode, 404);
    expect(isRetried, isTrue);
  });

  test('restart drops the bytes of a pause and starts from the first byte', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(controller);
    controller.pause();
    await pumpEventQueue();

    // Act
    final isRestarted = controller.restart();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    expect(isRestarted, isTrue);
    expect(harness.server.requests.last.headers['range'], isNull);
  });

  test('a restart while the pause still deletes its bytes waits for the '
      'deletion, then downloads from the first byte', () async {
    // Arrange
    final harness = await _slowImage();
    final storage = await _restartGated(harness);
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(controller);
    controller.pause();
    await pumpEventQueue();

    // Act
    controller.restart();
    await pumpEventQueue();
    final requestsBeforeDeletion = harness.server.requests.length;
    final stateBeforeDeletion = controller.value;
    storage.releaseDeletions();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    expect(requestsBeforeDeletion, 1);
    expect(stateBeforeDeletion, const ImageDownloadQueued());
    expect(harness.server.requests.last.headers['range'], isNull);
    final image = (controller.value as ImageDownloadCompleted).image;
    expect(File((image.location as LocalImageFile).path).readAsBytesSync(), patternOf(_size));
  });

  test('a restart at any step of a pause that stops never resumes from '
      'the bytes of that pause', () async {
    for (var step = 0; step < 24; step++) {
      // Arrange
      final harness = await _slowImage();
      final storage = await _restartGated(harness)
        ..releaseDeletions();
      final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
      await _untilRunning(controller);
      storage.onWriteFailed = () => unawaited(_afterMicrotasks(steps: step, then: controller.restart));

      // Act
      controller.pause();
      await eventually(condition: () => controller.value is ImageDownloadCompleted);

      // Assert
      expect(
        harness.server.requests.last.headers['range'],
        isNull,
        reason: 'restarted $step microtasks after the paused write stopped',
      );
      await NetworkImageCache.dispose();
    }
  });

  test('restart of a completed image gives it again from the device', () async {
    // Arrange
    final harness = await _slowImage(chunkDelay: Duration.zero);
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);
    final log = StateLog(controller);

    // Act
    controller.restart();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    expect(log.kinds, [ImageDownloadQueued, ImageDownloadCompleted]);
    expect(harness.server.countOf('/clip.png'), 1);
  });

  test('a controller disposed mid-download stops it and refuses every call', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = ImageDownloadController(url: harness.server.url('/clip.png'))..start();
    await _untilRunning(controller);
    final log = StateLog(controller);

    // Act
    controller.dispose();

    // Assert
    await eventually(condition: () => harness.fileNames.isEmpty);
    expect(controller.isDisposed, isTrue);
    expect([
      controller.start(),
      controller.pause(),
      controller.resume(),
      controller.cancel(),
      controller.retry(),
      controller.restart(),
      await controller.lookUp(),
    ], everyElement(isFalse));
    expect(log.states, isEmpty);
    expect(harness.entries.all.count(), 0);
  });

  test('a controller disposed while paused deletes the bytes kept', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = ImageDownloadController(url: harness.server.url('/clip.png'))..start();
    await _untilRunning(controller);
    controller.pause();
    await eventually(condition: () => harness.fileNames.any((n) => n.endsWith('.part')));

    // Act
    controller.dispose();

    // Assert
    await eventually(condition: () => harness.fileNames.isEmpty);
  });

  test('a controller of a cache not started fails with notInitialized, and '
      'retry works once it started', () async {
    // Arrange
    final controller = ImageDownloadController(url: Uri.parse('https://example.com/a.png'));
    addTearDown(controller.dispose);

    // Act
    controller.start();
    final before = controller.value;
    final harness = await _slowImage(chunkDelay: Duration.zero);
    final bound = _controllerOf(harness: harness, path: '/clip.png');
    bound.start();
    await eventually(condition: () => bound.value is ImageDownloadCompleted);

    // Assert
    expect(
      before,
      isA<ImageDownloadFailed>().having((state) => state.error.code, 'code', NetworkImageErrorCode.notInitialized),
    );
  });

  test('a controller keeps its image for the time to live it was given', () async {
    // Arrange
    final harness = await _slowImage(chunkDelay: Duration.zero);
    final controller = ImageDownloadController(url: harness.server.url('/clip.png'), ttl: const Duration(hours: 1));
    addTearDown(controller.dispose);

    // Act
    controller.start();
    await eventually(condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    final image = (controller.value as ImageDownloadCompleted).image;
    expect(image.expiresAt.difference(image.createdAt), const Duration(hours: 1));
    expect(controller.url, harness.server.url('/clip.png'));
  });

  test('the cache disposed under a running controller cancels it', () async {
    // Arrange
    final harness = await _slowImage(chunkDelay: const Duration(milliseconds: 20));
    final controller = _controllerOf(harness: harness, path: '/clip.png')..start();
    await eventually(condition: () => controller.value is ImageDownloadRunning);

    // Act
    await NetworkImageCache.dispose();

    // Assert
    await eventually(condition: () => controller.value is ImageDownloadCancelled);
  });

  test('lookUp completes with an image kept, without a request', () async {
    // Arrange
    final harness = await _slowImage(chunkDelay: Duration.zero);
    await harness.cache.image(url: harness.server.url('/clip.png'));
    final controller = _controllerOf(harness: harness, path: '/clip.png');

    // Act
    final isFound = await controller.lookUp();

    // Assert
    expect(isFound, isTrue);
    expect(controller.value, isA<ImageDownloadCompleted>());
    expect(harness.server.countOf('/clip.png'), 1);
  });

  test('lookUp of an image never seen stays idle without a request', () async {
    // Arrange
    final harness = await _slowImage();
    final controller = _controllerOf(harness: harness, path: '/clip.png');

    // Act
    final isFound = await controller.lookUp();

    // Assert
    expect(isFound, isFalse);
    expect(controller.value, const ImageDownloadIdle());
    expect(harness.server.requests, isEmpty);
  });

  test('two controllers of one URL share one download, and the one that '
      'paused finds it completed on resume', () async {
    // Arrange
    final harness = await _slowImage();
    final first = _controllerOf(harness: harness, path: '/clip.png')..start();
    final second = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(first);

    // Act
    first.pause();
    await eventually(condition: () => second.value is ImageDownloadCompleted);
    first.resume();
    await eventually(condition: () => first.value is ImageDownloadCompleted);

    // Assert
    expect(harness.server.countOf('/clip.png'), 1);
    expect(harness.fileNames.where((n) => n.endsWith('.part')), isEmpty);
  });

  test('two controllers that both pause stop the download and keep its '
      'bytes until the last one cancels', () async {
    // Arrange
    final harness = await _slowImage();
    final first = _controllerOf(harness: harness, path: '/clip.png')..start();
    final second = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(first);

    // Act
    first.pause();
    second.pause();
    await eventually(condition: () => harness.fileNames.any((n) => n.endsWith('.part')));
    first.cancel();
    await pumpEventQueue();
    final isKeptAfterOne = harness.fileNames.any((n) => n.endsWith('.part'));
    second.cancel();

    // Assert
    expect(isKeptAfterOne, isTrue);
    await eventually(condition: () => harness.fileNames.isEmpty);
    expect(harness.server.countOf('/clip.png'), 1);
  });

  test('a controller that cancels leaves the download to the other one', () async {
    // Arrange
    final harness = await _slowImage();
    final leaving = _controllerOf(harness: harness, path: '/clip.png')..start();
    final staying = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(leaving);

    // Act
    leaving.cancel();
    await eventually(condition: () => staying.value is ImageDownloadCompleted);

    // Assert
    expect(leaving.value, const ImageDownloadCancelled());
    expect(harness.server.countOf('/clip.png'), 1);
    final image = (staying.value as ImageDownloadCompleted).image;
    final path = (image.location as LocalImageFile).path;
    expect(File(path).readAsBytesSync(), patternOf(_size));
  });

  test('a paused controller resumes the bytes another one left', () async {
    // Arrange
    final harness = await CacheHarness.start();
    final served = RangedImage(bytes: patternOf(_size))..chunkDelay = const Duration(milliseconds: 5);
    harness.server.route(path: '/clip.png', route: served.answer);
    final first = _controllerOf(harness: harness, path: '/clip.png')..start();
    await _untilRunning(first);
    first.pause();
    await eventually(condition: () => harness.fileNames.any((n) => n.endsWith('.part')));
    final second = _controllerOf(harness: harness, path: '/clip.png');

    // Act
    second.start();
    await eventually(condition: () => second.value is ImageDownloadCompleted);

    // Assert
    expect(served.ranges.last, startsWith('bytes='));
    expect(served.statuses.last, 206);
    expect(first.value, isA<ImageDownloadPaused>());
  });

  test('a server asking to wait gives its Retry-After to the failure', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.route(
      path: '/busy.png',
      route: (request) async {
        request.response
          ..statusCode = 429
          ..headers.set('retry-after', '3');
        await request.response.close();
      },
    );
    final controller = _controllerOf(harness: harness, path: '/busy.png');

    // Act
    controller.start();
    await eventually(condition: () => controller.value is ImageDownloadFailed);

    // Assert
    final error = (controller.value as ImageDownloadFailed).error;
    expect(error.statusCode, 429);
    expect(error.retryAfter, const Duration(seconds: 3));
    expect(harness.server.countOf('/busy.png'), 1);
  });

  test('a controller of bytes that are no image fails as undecodable', () async {
    // Arrange
    final harness = await CacheHarness.start();
    harness.server.serveBytes(path: '/a.bin', bytes: Uint8List.fromList([1, 2, 3]));
    final controller = ImageDownloadController(url: harness.server.url('/a.bin'));
    addTearDown(controller.dispose);

    // Act
    controller.start();
    await eventually(condition: () => controller.value is ImageDownloadFailed);

    // Assert
    expect((controller.value as ImageDownloadFailed).error.code, NetworkImageErrorCode.undecodable);
  });
}
