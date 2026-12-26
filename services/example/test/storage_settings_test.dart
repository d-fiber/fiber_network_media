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

import 'package:clock/clock.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_services_network_media_example/fiber_services_network_media_example.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/media_seed.dart';

final DateTime _now = DateTime.utc(2026, 12, 7, 9);

void main() {
  late MediaSeed seed;
  late StorageSettings settings;

  setUp(() async {
    seed = MediaSeed(_now);
    await seed.initialize();
    settings = StorageSettings(store: seed.store, maxBytes: 100);
  });

  tearDown(() => seed.dispose());

  test('the room is counted kind by kind', () async {
    await seed.keep(path: 'a.png', kind: MediaKind.image, byteSize: 10);
    await seed.keep(path: 'b.png', kind: MediaKind.image, byteSize: 20);
    await seed.keep(path: 'c.mp4', kind: MediaKind.video, byteSize: 50);

    final usage = settings.usage();

    expect(usage, const [
      MediaUsage(kind: MediaKind.image, count: 2, bytes: 30),
      MediaUsage(kind: MediaKind.video, count: 1, bytes: 50),
    ]);
    expect(settings.totalBytes, 80);
  });

  test('the largest media come first', () async {
    await seed.keep(path: 'small.png', kind: MediaKind.image, byteSize: 5);
    await seed.keep(path: 'large.mp4', kind: MediaKind.video, byteSize: 60);
    await seed.keep(path: 'medium.png', kind: MediaKind.image, byteSize: 30);

    final largest = settings.largest(count: 2);

    expect(largest.map((media) => media.url.pathSegments.last), ['large.mp4', 'medium.png']);
  });

  test('clearing a kind deletes its files and tells the app', () async {
    final image = await seed.keep(path: 'a.png', kind: MediaKind.image, byteSize: 10);
    final video = await seed.keep(path: 'c.mp4', kind: MediaKind.video, byteSize: 50);
    final told = <Uri>[];
    final removals = mediaRemovals.listen((removal) => told.addAll(removal.urlsOf(MediaKind.image)));
    addTearDown(removals.cancel);

    await settings.clear(kind: MediaKind.image);

    expect(told, [image]);
    expect(await seed.hasFile(url: image, kind: MediaKind.image), isFalse);
    expect(await seed.hasFile(url: video, kind: MediaKind.video), isTrue);
  });

  test('trimming deletes the expired, the unused, then the oldest', () async {
    await seed.keep(path: 'expired.png', kind: MediaKind.image, byteSize: 10, expiresIn: const Duration(days: -1));
    await seed.keep(path: 'forgotten.mp4', kind: MediaKind.video, byteSize: 10, shownAgo: const Duration(days: 40));
    await seed.keep(path: 'old.png', kind: MediaKind.image, byteSize: 60, shownAgo: const Duration(days: 2));
    await seed.keep(path: 'new.png', kind: MediaKind.image, byteSize: 60);

    await withClock(Clock.fixed(_now), settings.trim);

    expect(settings.largest().map((media) => media.url.pathSegments.last), ['new.png']);
  });

  test('removing one medium keeps the others', () async {
    final kept = await seed.keep(path: 'a.png', kind: MediaKind.image, byteSize: 10);
    final removed = await seed.keep(path: 'b.png', kind: MediaKind.image, byteSize: 10);

    await settings.remove(removed);

    expect(settings.largest().map((media) => media.url), [kept]);
  });
}
