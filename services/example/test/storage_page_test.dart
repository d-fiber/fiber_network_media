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

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_services_network_media_example/fiber_services_network_media_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/media_seed.dart';

Future<void> _pumpUntil({required WidgetTester tester, required bool Function() condition}) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
}

void main() {
  late MediaSeed seed;

  setUp(() async {
    seed = MediaSeed(DateTime.now().toUtc());
    await seed.initialize();
    await seed.keep(path: 'a.png', kind: MediaKind.image, byteSize: 10);
    await seed.keep(path: 'c.mp4', kind: MediaKind.video, byteSize: 50);
  });

  tearDown(() => seed.dispose());

  Widget page() => MaterialApp(
    home: StoragePage(settings: StorageSettings(store: seed.store)),
  );

  testWidgets('each kind shows the room it takes', (tester) async {
    await tester.pumpWidget(page());

    expect(find.text('60 bytes in all'), findsOneWidget);
    expect(find.text('1 files, 10 bytes'), findsOneWidget);
    expect(find.text('1 files, 50 bytes'), findsOneWidget);
  });

  testWidgets('clearing a kind leaves the others', (tester) async {
    await tester.pumpWidget(page());

    await tester.tap(find.byTooltip('Clear image'));
    await _pumpUntil(tester: tester, condition: () => find.text('50 bytes in all').evaluate().isNotEmpty);

    expect(find.text('50 bytes in all'), findsOneWidget);
    expect(find.text('image'), findsNothing);
  });

  testWidgets('clearing everything leaves nothing', (tester) async {
    await tester.pumpWidget(page());

    await tester.tap(find.text('Clear all'));
    await _pumpUntil(tester: tester, condition: () => find.text('0 bytes in all').evaluate().isNotEmpty);

    expect(find.text('0 bytes in all'), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
  });
}
