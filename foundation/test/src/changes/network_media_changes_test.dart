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
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';

void main() {
  test('a listener gets each removal before announce returns', () {
    // Arrange
    final removals = <MediaRemoval>[];
    final subscription = NetworkMediaChanges.removals.listen(removals.add);
    final removal = MediaRemoval([entryOf(path: 'a.png')]);

    // Act
    NetworkMediaChanges.announce(removal);

    // Assert
    expect(removals, [removal]);
    addTearDown(subscription.cancel);
  });

  test('a removal without any entry is not announced', () {
    // Arrange
    final removals = <MediaRemoval>[];
    final subscription = NetworkMediaChanges.removals.listen(removals.add);

    // Act
    NetworkMediaChanges.announce(const MediaRemoval([]));

    // Assert
    expect(removals, isEmpty);
    addTearDown(subscription.cancel);
  });

  test('a removal announced before the listen is not replayed', () {
    // Arrange
    NetworkMediaChanges.announce(MediaRemoval([entryOf(path: 'a.png')]));
    final removals = <MediaRemoval>[];

    // Act
    final subscription = NetworkMediaChanges.removals.listen(removals.add);

    // Assert
    expect(removals, isEmpty);
    addTearDown(subscription.cancel);
  });

  test('urlsOf gives the URLs of one kind only', () {
    // Arrange
    final removal = MediaRemoval([
      entryOf(path: 'a.png'),
      entryOf(path: 'b.mp4', kind: MediaKind.video),
      entryOf(path: 'c.png'),
    ]);

    // Act
    final urls = removal.urlsOf(MediaKind.image);

    // Assert
    expect(urls, [Uri.parse('https://example.com/a.png'), Uri.parse('https://example.com/c.png')]);
  });
}
