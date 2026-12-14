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

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cache_harness.dart';

/// Starts a [CacheHarness] with [options] in real time, released in real
/// time at the end of the widget test of [tester].
Future<CacheHarness> startCacheFor({
  required WidgetTester tester,
  NetworkImageCacheOptions options = const NetworkImageCacheOptions(),
}) async {
  HttpOverrides.global = null;
  final harness = await tester.runAsync(
    () => CacheHarness.start(
      options: options,
      releaseWith: (release) async {
        var isReleased = false;
        unawaited(release().whenComplete(() => isReleased = true));
        await pumpUntil(tester: tester, condition: () => isReleased);
      },
    ),
  );
  if (harness == null) {
    throw StateError('The harness did not start.');
  }
  return harness;
}

/// Lets real time pass and pumps frames until [condition] holds, for the
/// downloads, the files and the decoding of a widget test.
Future<void> pumpUntil({
  required WidgetTester tester,
  required bool Function() condition,
  Duration within = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(within);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('The condition still did not hold after $within.');
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
}

/// [child] with a direction, as a widget test needs around an image.
Widget inApp(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: child),
);

/// The finder of the images on screen whose provider is a [T].
Finder imagesOf<T>() => find.byWidgetPredicate(
  (widget) =>
      widget is Image &&
      switch (widget.image) {
        final ResizeImage resized => resized.imageProvider is T,
        final provider => provider is T,
      },
);

/// Whether an image whose provider is a [T] painted its first frame.
bool isPainted<T>(WidgetTester tester) => tester
    .widgetList<RawImage>(find.descendant(of: imagesOf<T>(), matching: find.byType(RawImage)))
    .any((raw) => raw.image != null);
