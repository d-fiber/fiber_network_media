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

import 'package:fiber_network_media/caching.dart';
import 'package:fiber_network_media/fiber_network_media.dart' show announceMediaRemoval;
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';

void main() {
  test('the entries of a cache find what it stores and marks as used', () async {
    // Arrange
    final entries = MediaCacheEntries();
    await entries.initialize(isInMemory: true);
    addTearDown(entries.dispose);
    final entry = entryOf(path: 'avatar.png');
    final usedAt = start.add(const Duration(hours: 1));

    // Act
    entries.save(entry);
    entries.keys([entry.id]).markUsed(usedAt);

    // Assert
    expect(entries.url(Uri.parse('https://example.com/avatar.png')).get()?.lastUsedAt, usedAt);
  });

  test('a cache clears its own kind and leaves the others alone', () async {
    // Arrange
    final entries = MediaCacheEntries();
    await entries.initialize(isInMemory: true);
    addTearDown(entries.dispose);
    final image = entryOf(path: 'a.png');
    final video = entryOf(path: 'b.mp4', kind: MediaKind.video);
    entries
      ..save(image)
      ..save(video);

    // Act
    entries.kind(MediaKind.image).delete();

    // Assert
    expect(entries.key(image.id).get(), isNull);
    expect(entries.key(video.id).get()?.url, video.url);
  });

  test('a cache hears what the services announce', () {
    // Arrange
    final removals = <MediaRemoval>[];
    final subscription = mediaRemovals.listen(removals.add);
    addTearDown(subscription.cancel);
    final removal = MediaRemoval([entryOf(path: 'a.png')]);

    // Act
    announceMediaRemoval(removal);

    // Assert
    expect(removals, [removal]);
  });
}
