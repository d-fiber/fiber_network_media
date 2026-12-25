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

import 'package:clock/clock.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_network_media/files.dart';
import 'package:fiber_network_media_example/fiber_network_media_example.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _monday = DateTime.utc(2026, 12, 7, 9);

Stream<List<int>> _bytes(int count) => Stream.value(List<int>.filled(count, 7));

void main() {
  late Directory folder;
  late MediaFiles files;
  late VideoShelf shelf;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('video_shelf_');
    files = MediaFiles(() async => folder);
    shelf = VideoShelf(entries: await MediaEntries.inMemory(), files: files, maxBytes: 100);
    await shelf.prepare();
  });

  tearDown(() async {
    await shelf.close();
    folder.deleteSync(recursive: true);
  });

  test('a saved video keeps its facts and plays from its file', () async {
    final entry = await shelf.save(video: bee, mimeType: 'video/mp4', bytes: _bytes(40));

    final path = shelf.play(bee.url);

    expect(entry.kind, MediaKind.video);
    expect(entry.duration, bee.duration);
    expect(entry.extras?.valueOf('title'), 'Bee');
    expect(File(path ?? '').lengthSync(), 40);
    expect(shelf.playing, bee.url);
  });

  test('the budget deletes the video watched longest ago', () async {
    await withClock(Clock.fixed(_monday), () => shelf.save(video: bee, mimeType: 'video/mp4', bytes: _bytes(60)));

    await withClock(
      Clock.fixed(_monday.add(const Duration(hours: 1))),
      () => shelf.save(video: butterfly, mimeType: 'video/mp4', bytes: _bytes(60)),
    );

    expect(shelf.saved().map((entry) => entry.uri), [butterfly.url]);
    expect(shelf.totalBytes, 60);
    expect(await files.fileNames(), hasLength(1));
  });

  test('the video playing is never deleted by the budget', () async {
    await shelf.save(video: bee, mimeType: 'video/mp4', bytes: _bytes(60));
    shelf.play(bee.url);

    await shelf.save(video: butterfly, mimeType: 'video/mp4', bytes: _bytes(60));

    expect(shelf.saved(), hasLength(2));
  });

  test('an expired video is not played and goes at the next start', () async {
    await withClock(Clock.fixed(_monday), () => shelf.save(video: bee, mimeType: 'video/mp4', bytes: _bytes(40)));
    final later = Clock.fixed(_monday.add(const Duration(days: 31)));

    final path = withClock(later, () => shelf.play(bee.url));
    await withClock(later, shelf.prepare);

    expect(path, isNull);
    expect(shelf.saved(), isEmpty);
    expect(await files.fileNames(), isEmpty);
  });

  test('a download that fails leaves nothing once the shelf starts', () async {
    final failing = Stream<List<int>>.error(const HttpException('connection closed'));
    await expectLater(shelf.save(video: bee, mimeType: 'video/mp4', bytes: failing), throwsA(isA<HttpException>()));

    await shelf.prepare();

    expect(shelf.saved(), isEmpty);
    expect(folder.listSync(), isEmpty);
  });

  test('the video the services removed stops playing', () async {
    final entry = await shelf.save(video: bee, mimeType: 'video/mp4', bytes: _bytes(40));
    shelf.play(bee.url);

    NetworkMediaChanges.announce(MediaRemoval([entry]));

    expect(shelf.playing, isNull);
  });
}
