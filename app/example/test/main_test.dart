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
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/testing.dart';
import 'package:fiber_app_network_media_example/download_on_demand.dart';
import 'package:fiber_app_network_media_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<Uint8List> _png() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0, 0, 8, 4), ui.Paint()..color = const ui.Color(0xFF3366CC));
  final image = await recorder.endRecording().toImage(8, 4);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data?.buffer.asUint8List() ?? Uint8List(0);
}

Future<void> _pumpUntil({required WidgetTester tester, required bool Function() condition}) async {
  for (var i = 0; i < 500 && !condition(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
}

Future<void> _dispose(WidgetTester tester) async {
  var isDisposed = false;
  unawaited(NetworkImageCache.dispose().whenComplete(() => isDisposed = true));
  await _pumpUntil(tester: tester, condition: () => isDisposed);
}

void main() {
  late Directory folder;

  setUp(() async {
    final png = await _png();
    folder = Directory.systemTemp.createTempSync('image_example_');
    startNetworkImageCacheForTest(
      client: MockClient((request) async => http.Response.bytes(png, 200, headers: {'content-type': 'image/jpeg'})),
      folder: folder,
    );
  });

  tearDown(() => folder.deleteSync(recursive: true));

  testWidgets('the images are downloaded, kept and shown', (tester) async {
    await tester.pumpWidget(const ImageExample());
    await _pumpUntil(
      tester: tester,
      condition: () =>
          NetworkImageCache.instance.peek(owl) != null && NetworkImageCache.instance.peek(owlForAnHour) != null,
    );

    expect(NetworkImageCache.instance.peek(owl)?.blurHash?.isValid, isTrue);
    expect(find.byType(NetworkImageView), findsNWidgets(3));
    await _dispose(tester);
  });

  testWidgets('the image on demand shows its size once kept', (tester) async {
    await tester.pumpWidget(const ImageExample());
    await tester.scrollUntilVisible(find.text('Download'), 200);
    await tester.ensureVisible(find.text('Download'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Download'));
    await _pumpUntil(tester: tester, condition: () => find.text('8 x 4').evaluate().isNotEmpty);

    expect(find.text('8 x 4'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('the delete button empties the cache', (tester) async {
    await tester.pumpWidget(const ImageExample());
    await _pumpUntil(tester: tester, condition: () => NetworkImageCache.instance.peek(owl) != null);

    await tester.tap(find.byTooltip('Clear the cache'));
    await _pumpUntil(tester: tester, condition: () => NetworkImageCache.instance.peek(owl) == null);

    expect(NetworkImageCache.instance.peek(owl), isNull);
    await _dispose(tester);
  });

  testWidgets('the image on demand waits for its button, then downloads', (tester) async {
    await tester.pumpWidget(const ImageExample());
    await tester.scrollUntilVisible(find.text('Download'), 200);
    await tester.ensureVisible(find.text('Download'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    final before = NetworkImageCache.instance.peek(puffin);

    await tester.tap(find.text('Download'));
    await _pumpUntil(tester: tester, condition: () => NetworkImageCache.instance.peek(puffin) != null);

    expect(before, isNull);
    expect(NetworkImageCache.instance.peek(puffin), isNotNull);
    await tester.pump();
    expect(find.text('Download'), findsNothing);
    await _dispose(tester);
  });
}
