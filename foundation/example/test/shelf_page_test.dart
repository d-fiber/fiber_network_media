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

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_network_media/files.dart';
import 'package:fiber_network_media_example/fiber_network_media_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpUntil({required WidgetTester tester, required bool Function() condition}) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
}

void main() {
  late Directory folder;
  late VideoShelf shelf;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('shelf_page_');
    shelf = VideoShelf(entries: await MediaEntries.inMemory(), files: MediaFiles(() async => folder), maxBytes: 1000);
    await shelf.prepare();
  });

  tearDown(() async {
    await shelf.close();
    folder.deleteSync(recursive: true);
  });

  Widget page() => MaterialApp(
    home: ShelfPage(shelf: shelf, catalog: catalog, download: (url) => Stream.value(List<int>.filled(25, 1))),
  );

  testWidgets('nothing is saved at first', (tester) async {
    await tester.pumpWidget(page());

    expect(find.text('Not saved'), findsNWidgets(2));
    expect(find.text('0 of 1000 bytes'), findsOneWidget);
  });

  testWidgets('a video saved shows its size, then plays', (tester) async {
    await tester.pumpWidget(page());
    await tester.tap(find.byTooltip('Save Bee'));
    await _pumpUntil(tester: tester, condition: () => find.text('Saved, 25 bytes').evaluate().isNotEmpty);

    await tester.tap(find.byTooltip('Play Bee'));
    await tester.pump();

    expect(find.text('Playing, 25 bytes'), findsOneWidget);
    expect(find.text('25 of 1000 bytes'), findsOneWidget);
  });
}
