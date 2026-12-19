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
import 'dart:math';

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/cache_harness.dart';
import '../support/ranged_image.dart';
import '../support/test_images.dart';
import '../support/widget_harness.dart';

void main() {
  late Uint8List png;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    png = await pngOf(width: 64, height: 48);
  });

  tearDown(() => PaintingBinding.instance.imageCache.clear());

  Future<void> wait({required WidgetTester tester, required Duration duration}) async {
    await tester.runAsync(() => Future<void>.delayed(duration));
    await tester.pump();
  }

  NetworkImageViewController controllerOf() {
    final controller = NetworkImageViewController();
    addTearDown(controller.dispose);
    return controller;
  }

  RangedImage slowImage({required CacheHarness harness, required String path}) {
    final served = RangedImage(bytes: Uint8List.fromList([...png, ...Uint8List(200000)]))
      ..contentType = 'image/png'
      ..chunkSize = 8192
      ..chunkDelay = const Duration(milliseconds: 5);
    harness.server.route(path: path, route: served.answer);
    return served;
  }

  testWidgets('without autoStart, an image never seen draws its placeholder '
      'and asks nothing', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);

    // Act
    await tester.pumpWidget(
      inApp(
        NetworkImageView(
          url: harness.server.url('/a.png'),
          isStartedAutomatically: false,
          width: 64,
          height: 48,
          placeholder: const Text('tap to load'),
        ),
      ),
    );
    await wait(tester: tester, duration: const Duration(milliseconds: 300));

    // Assert
    expect(find.text('tap to load'), findsOneWidget);
    expect(harness.server.requests, isEmpty);
    expect(imagesOf<CachedImageProvider>(), findsNothing);
  });

  testWidgets('without autoStart, an image kept on the device is drawn '
      'without a request', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    await tester.runAsync(() => harness.cache.image(url: url));
    final controller = controllerOf();

    // Act
    await tester.pumpWidget(
      inApp(NetworkImageView(url: url, controller: controller, isStartedAutomatically: false, width: 64, height: 48)),
    );

    // Assert
    expect(imagesOf<BlurHashImage>(), findsOneWidget);
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    expect(controller.value, isA<ImageDownloadCompleted>());
    expect(harness.server.countOf('/a.png'), 1);
  });

  testWidgets('without autoStart, the controller starts the download', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    final controller = controllerOf();
    await tester.pumpWidget(
      inApp(NetworkImageView(url: url, controller: controller, isStartedAutomatically: false, width: 64, height: 48)),
    );
    await wait(tester: tester, duration: const Duration(milliseconds: 50));

    // Act
    controller.start();

    // Assert
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    expect(harness.server.countOf('/a.png'), 1);
  });

  testWidgets('autoStart turned on starts an idle download', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    await tester.pumpWidget(inApp(NetworkImageView(url: url, isStartedAutomatically: false, width: 64, height: 48)));
    await wait(tester: tester, duration: const Duration(milliseconds: 50));

    // Act
    await tester.pumpWidget(inApp(NetworkImageView(url: url, width: 64, height: 48)));

    // Assert
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
  });

  testWidgets('a widget given another URL stops the first download and '
      'draws the second image', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    slowImage(harness: harness, path: '/slow.png');
    harness.server.serveBytes(path: '/b.png', bytes: png);
    await tester.pumpWidget(inApp(NetworkImageView(url: harness.server.url('/slow.png'), width: 64, height: 48)));
    await pumpUntil(tester: tester, condition: () => harness.fileNames.isNotEmpty);

    // Act
    await tester.pumpWidget(inApp(NetworkImageView(url: harness.server.url('/b.png'), width: 64, height: 48)));

    // Assert
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    await pumpUntil(tester: tester, condition: () => harness.entries.count() == 1 && harness.fileNames.length == 1);
    await wait(tester: tester, duration: const Duration(milliseconds: 100));
    expect(harness.fileNames, hasLength(1));
  });

  testWidgets('a widget given another controller follows it, and leaves the '
      'first one as it was', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    final first = controllerOf();
    final second = controllerOf();
    await tester.pumpWidget(
      inApp(NetworkImageView(url: url, controller: first, isStartedAutomatically: false, width: 64, height: 48)),
    );

    // Act
    await tester.pumpWidget(inApp(NetworkImageView(url: url, controller: second, width: 64, height: 48)));

    // Assert
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    expect(first.value, const ImageDownloadIdle());
    expect(first.isDisposed, isFalse);
    expect(second.value, isA<ImageDownloadCompleted>());
  });

  testWidgets('a controller already driving a widget draws invalidOptions '
      'in a second one', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    final controller = controllerOf();

    // Act
    await tester.pumpWidget(
      inApp(
        Column(
          children: [
            NetworkImageView(
              url: harness.server.url('/a.png'),
              controller: controller,
              isStartedAutomatically: false,
              width: 10,
              height: 10,
            ),
            NetworkImageView(
              url: harness.server.url('/b.png'),
              controller: controller,
              width: 10,
              height: 10,
              errorBuilder: (context, error) => Text('second ${error.code.name}'),
            ),
          ],
        ),
      ),
    );

    // Assert
    expect(find.text('second invalidOptions'), findsOneWidget);
    expect(controller.isAttached.value, isTrue);
    expect(harness.server.requests, isEmpty);
  });

  testWidgets('a widget removed while its controller paused hands the '
      'controller back to idle and deletes the bytes kept', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    slowImage(harness: harness, path: '/slow.png');
    final url = harness.server.url('/slow.png');
    final controller = controllerOf();
    await tester.pumpWidget(inApp(NetworkImageView(url: url, controller: controller, width: 64, height: 48)));
    await pumpUntil(tester: tester, condition: () => (controller.progress.value?.receivedBytes ?? 0) > 50000);
    controller.pause();
    await pumpUntil(tester: tester, condition: () => harness.fileNames.any((n) => n.endsWith('.part')));

    // Act
    await tester.pumpWidget(inApp(const SizedBox()));

    // Assert
    expect(controller.value, const ImageDownloadIdle());
    expect(controller.isAttached.value, isFalse);
    expect(controller.resume(), isFalse);
    await pumpUntil(tester: tester, condition: () => !harness.fileNames.any((n) => n.endsWith('.part')));
  });

  testWidgets('a controller whose widget left goes back to idle, and its '
      'calls do nothing', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    slowImage(harness: harness, path: '/slow.png');
    final url = harness.server.url('/slow.png');
    final controller = controllerOf();
    await tester.pumpWidget(inApp(NetworkImageView(url: url, controller: controller, width: 64, height: 48)));
    await pumpUntil(tester: tester, condition: () => controller.value is ImageDownloadRunning);

    // Act
    await tester.pumpWidget(inApp(const SizedBox()));

    // Assert
    expect(controller.status.value, ImageDownloadStatus.idle);
    expect(controller.progress.value, isNull);
    expect([
      controller.start(),
      controller.pause(),
      controller.resume(),
      controller.cancel(),
      controller.retry(),
      controller.restart(),
    ], everyElement(isFalse));
    await pumpUntil(tester: tester, condition: () => harness.fileNames.every((n) => !n.endsWith('.part')));
    await wait(tester: tester, duration: const Duration(milliseconds: 100));
  });

  testWidgets('a controller follows the new image when its widget shows '
      'another URL', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server
      ..serveBytes(path: '/a.png', bytes: png)
      ..serveBytes(path: '/b.png', bytes: png);
    final controller = controllerOf();
    Widget viewOf(String path) =>
        inApp(NetworkImageView(url: harness.server.url(path), controller: controller, width: 64, height: 48));
    await tester.pumpWidget(viewOf('/a.png'));
    await pumpUntil(tester: tester, condition: () => controller.value is ImageDownloadCompleted);

    // Act
    await tester.pumpWidget(viewOf('/b.png'));
    await pumpUntil(tester: tester, condition: () => controller.image.value?.url == harness.server.url('/b.png'));

    // Assert
    expect(controller.isAttached.value, isTrue);
    expect(controller.status.value, ImageDownloadStatus.completed);
  });

  testWidgets('the observables of a controller follow the download', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    slowImage(harness: harness, path: '/slow.png');
    final controller = controllerOf();
    final statuses = <ImageDownloadStatus>[];
    final progresses = <DownloadProgress?>[];
    final attachments = <bool>[];
    final subscriptions = [
      controller.status.stream.listen(statuses.add),
      controller.progress.stream.listen(progresses.add),
      controller.isAttached.stream.listen(attachments.add),
    ];
    addTearDown(() async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    });

    // Act
    await tester.pumpWidget(
      inApp(NetworkImageView(url: harness.server.url('/slow.png'), controller: controller, width: 64, height: 48)),
    );
    await pumpUntil(tester: tester, condition: () => controller.value is ImageDownloadCompleted);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));

    // Assert
    expect(statuses.first, ImageDownloadStatus.idle);
    expect(statuses, contains(ImageDownloadStatus.running));
    expect(statuses.last, ImageDownloadStatus.completed);
    expect(progresses.whereType<DownloadProgress>(), isNotEmpty);
    expect(progresses.last, isNull);
    expect(attachments, [false, true]);
    expect(controller.image.value, isA<CachedImage>());
    expect(controller.error.value, isNull);
  });

  testWidgets('a download of many chunks rebuilds the widget a few times '
      'only', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    slowImage(harness: harness, path: '/slow.png');
    final url = harness.server.url('/slow.png');
    final controller = controllerOf();
    var notifications = 0;
    controller.addListener(() => notifications++);
    var builds = 0;

    // Act
    await tester.pumpWidget(
      inApp(
        NetworkImageView(
          url: url,
          controller: controller,
          width: 64,
          height: 48,
          placeholder: Builder(
            builder: (context) {
              builds++;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    await pumpUntil(tester: tester, condition: () => controller.value is ImageDownloadCompleted);

    // Assert
    debugPrint(
      'A download sent in 26 chunks: $notifications notifications of the '
      'controller, $builds builds of the placeholder',
    );
    expect(notifications, greaterThan(10));
    expect(builds, lessThanOrEqualTo(5));
  });

  testWidgets('the image gives its label to the screen readers once drawn', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final semantics = tester.ensureSemantics();

    // Act
    await tester.pumpWidget(
      inApp(NetworkImageView(url: harness.server.url('/a.png'), width: 64, height: 48, semanticLabel: 'The cover')),
    );
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));

    // Assert
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('The cover'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('an image of unknown size is square', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);

    // Act
    await tester.pumpWidget(
      inApp(NetworkImageView(url: harness.server.url('/a.png'), isStartedAutomatically: false, width: 100)),
    );

    // Assert
    expect(tester.getSize(find.byType(NetworkImageView)), const Size(100, 100));
  });

  testWidgets('a failed image is drawn after a retry of its controller', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    final url = harness.server.url('/late.png');
    final controller = controllerOf();
    await tester.pumpWidget(
      inApp(
        NetworkImageView(
          url: url,
          controller: controller,
          width: 64,
          height: 48,
          errorBuilder: (context, error) => Text('${error.statusCode}'),
        ),
      ),
    );
    await pumpUntil(tester: tester, condition: () => find.text('404').evaluate().isNotEmpty);
    harness.server.serveBytes(path: '/late.png', bytes: png);

    // Act
    controller.retry();

    // Assert
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    expect(find.text('404'), findsNothing);
  });

  testWidgets('an image without autoStart shows its progress through '
      'the controller, then the image', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    final served = RangedImage(bytes: Uint8List.fromList([...png, ...patternOf(300000)]))
      ..chunkDelay = const Duration(milliseconds: 3);
    harness.server.route(path: '/large.png', route: served.answer);
    final url = harness.server.url('/large.png');
    final controller = controllerOf();
    await tester.pumpWidget(
      inApp(
        Column(
          children: [
            NetworkImageView(url: url, controller: controller, isStartedAutomatically: false, width: 160, height: 90),
            ValueListenableBuilder<ImageDownloadState>(
              valueListenable: controller,
              builder: (context, state, _) => Text(switch (state) {
                ImageDownloadIdle() => 'download',
                ImageDownloadRunning(:final progress) => '${((progress.fraction ?? 0) * 100).round()} %',
                ImageDownloadCompleted() => 'done',
                _ => 'waiting',
              }),
            ),
          ],
        ),
      ),
    );
    await wait(tester: tester, duration: const Duration(milliseconds: 50));
    final before = find.text('download').evaluate().length;

    // Act
    controller.start();
    await pumpUntil(tester: tester, condition: () => find.textContaining(' %').evaluate().isNotEmpty);

    // Assert
    expect(before, 1);
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    expect(find.text('done'), findsOneWidget);
  });

  testWidgets('a cache restarted under mounted widgets leaves them '
      'cancelled, and widgets built again load', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    slowImage(harness: harness, path: '/slow.png');
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final controller = controllerOf();
    await tester.pumpWidget(
      inApp(NetworkImageView(url: harness.server.url('/slow.png'), controller: controller, width: 64, height: 48)),
    );
    await pumpUntil(tester: tester, condition: () => controller.value is ImageDownloadRunning);

    // Act
    var isRestarted = false;
    unawaited(harness.restart().whenComplete(() => isRestarted = true));
    await pumpUntil(tester: tester, condition: () => isRestarted);
    await pumpUntil(tester: tester, condition: () => controller.value is ImageDownloadCancelled);
    await tester.pumpWidget(
      inApp(
        NetworkImageView(
          url: harness.server.url('/a.png'),
          key: const ValueKey('after restart'),
          width: 64,
          height: 48,
        ),
      ),
    );

    // Assert
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
  });

  testWidgets('a list of 200 images scrolled fast stops the downloads that '
      'left the screen and builds only the rows near the screen', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    for (var i = 0; i < 200; i++) {
      harness.server.route(
        path: '/$i.png',
        route:
            (RangedImage(bytes: Uint8List.fromList([...png, ...Uint8List(40000)]))
                  ..contentType = 'image/png'
                  ..chunkSize = 4096
                  ..chunkDelay = const Duration(milliseconds: 4))
                .answer,
      );
    }
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView.builder(
          controller: scroll,
          itemCount: 200,
          itemExtent: 60,
          itemBuilder: (context, i) => NetworkImageView(url: harness.server.url('/$i.png'), width: 80, height: 60),
        ),
      ),
    );
    final screenHeight = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final nearScreen = ((screenHeight + 2 * RenderAbstractViewport.defaultCacheExtent) / 60).ceil() + 1;
    final mounted = <int>[];

    // Act
    for (var step = 1; step <= 40; step++) {
      scroll.jumpTo(step * 300);
      await tester.pump(const Duration(milliseconds: 16));
      mounted.add(find.byType(NetworkImageView, skipOffstage: false).evaluate().length);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    }
    await wait(tester: tester, duration: const Duration(seconds: 1));

    // Assert
    final asked = harness.server.requests.length;
    final kept = harness.entries.count();
    debugPrint(
      '200 images scrolled in 40 jumps: $asked requests, $kept kept, '
      'at most ${mounted.reduce(max)} rows built of $nearScreen near the screen',
    );
    expect(kept, lessThan(60));
    expect(mounted, everyElement(inInclusiveRange(1, nearScreen)));
    await pumpUntil(
      tester: tester,
      condition: () => harness.fileNames.every((n) => !n.endsWith('.part')),
      within: const Duration(seconds: 30),
    );
  });
}
