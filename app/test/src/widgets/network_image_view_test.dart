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

import 'dart:typed_data';

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_images.dart';
import '../../support/widget_harness.dart';

void main() {
  late Uint8List png;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    png = await pngOf(width: 64, height: 48);
  });

  tearDown(() => PaintingBinding.instance.imageCache.clear());

  testWidgets('an image seen before draws its blurhash, then fades to itself', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    final image = await tester.runAsync(() => harness.cache.image(url: url));

    // Act
    await tester.pumpWidget(inApp(NetworkImageView(url: url, width: 64, height: 48)));

    // Assert
    expect(imagesOf<BlurHashImage>(), findsOneWidget);
    expect(tester.widget<Image>(imagesOf<BlurHashImage>()).image, BlurHashImage(image?.blurHash ?? const BlurHash('')));
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    await tester.pumpAndSettle();
    expect(imagesOf<BlurHashImage>(), findsNothing);
    expect(imagesOf<CachedImageProvider>(), findsOneWidget);
  });

  testWidgets('a new image draws the placeholder, then itself', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');

    // Act
    await tester.pumpWidget(
      inApp(NetworkImageView(url: url, width: 64, height: 48, placeholder: const Text('loading'))),
    );

    // Assert
    expect(find.text('loading'), findsOneWidget);
    expect(imagesOf<CachedImageProvider>(), findsNothing);
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
    await tester.pumpAndSettle();
    expect(find.text('loading'), findsNothing);
  });

  testWidgets('a blurhash given by the app is drawn at once', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    const hash = BlurHash('LEHV6nWB2yk8pyo0adR*.7kCMdnj');

    // Act
    await tester.pumpWidget(
      inApp(NetworkImageView(url: harness.server.url('/a.png'), blurHash: hash, width: 10, height: 10)),
    );

    // Assert
    expect(tester.widget<Image>(imagesOf<BlurHashImage>()).image, const BlurHashImage(hash));
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
  });

  testWidgets('a missing image draws what the error builder gives', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    NetworkImageException? failure;

    // Act
    await tester.pumpWidget(
      inApp(
        NetworkImageView(
          url: harness.server.url('/none.png'),
          errorBuilder: (context, error) {
            failure = error;
            return const Text('broken');
          },
        ),
      ),
    );
    await pumpUntil(tester: tester, condition: () => find.text('broken').evaluate().isNotEmpty);

    // Assert
    expect(failure?.code, NetworkImageErrorCode.httpStatus);
    expect(failure?.statusCode, 404);
  });

  testWidgets('an image whose widget left stops downloading', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.route(
      path: '/slow.png',
      route: (request) async {
        request.response
          ..contentLength = png.length * 1000
          ..add(png);
        await request.response.flush();
        await Future<void>.delayed(const Duration(seconds: 3));
      },
    );
    await tester.pumpWidget(inApp(NetworkImageView(url: harness.server.url('/slow.png'), width: 10, height: 10)));
    await pumpUntil(tester: tester, condition: () => harness.fileNames.isNotEmpty);

    // Act
    await tester.pumpWidget(inApp(const SizedBox()));

    // Assert
    await pumpUntil(tester: tester, condition: () => harness.fileNames.isEmpty);
    expect(harness.entries.count(), 0);
  });

  testWidgets('an image without a started cache draws its error', (tester) async {
    // Act
    await tester.pumpWidget(
      inApp(
        NetworkImageView(
          url: Uri.parse('https://example.com/a.png'),
          errorBuilder: (context, error) => Text(error.code.name),
        ),
      ),
    );

    // Assert
    expect(find.text('notInitialized'), findsOneWidget);
  });

  testWidgets('an image takes the ratio of its stored size before it loads', (tester) async {
    // Arrange
    final harness = await startCacheFor(tester: tester);
    harness.server.serveBytes(path: '/a.png', bytes: png);
    final url = harness.server.url('/a.png');
    await tester.runAsync(() => harness.cache.image(url: url));

    // Act
    await tester.pumpWidget(inApp(NetworkImageView(url: url, width: 128)));

    // Assert
    expect(tester.getSize(find.byType(NetworkImageView)), const Size(128, 96));
    await pumpUntil(tester: tester, condition: () => isPainted<CachedImageProvider>(tester));
  });

  testWidgets('a blurhash out of range draws an empty placeholder, without an error', (tester) async {
    // Arrange
    final view = NetworkImageView(
      url: Uri.parse('http://127.0.0.1:9/never.png'),
      isStartedAutomatically: false,
      width: 40,
      height: 40,
      blurHash: const BlurHash('00~~~~'),
    );

    // Act
    await tester.pumpWidget(inApp(view));
    await tester.pump();

    // Assert
    expect(tester.takeException(), isNull);
    expect(imagesOf<BlurHashImage>(), findsNothing);
  });
}
