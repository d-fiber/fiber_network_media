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

import 'package:fiber_services_network_media/fiber_services_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/store_harness.dart';

void main() {
  test('two media of the same facts are equal', () {
    // Arrange
    final first = StoredMedia.of(mediaAt(path: 'a.png'));
    final second = StoredMedia.of(mediaAt(path: 'a.png'));

    // Act
    final isSame = first == second;

    // Assert
    expect(isSame, isTrue);
    expect(first.hashCode, second.hashCode);
  });

  test('the size tells two media apart', () {
    // Arrange
    final small = StoredMedia.of(mediaAt(path: 'a.png', byteSize: 1));
    final large = StoredMedia.of(mediaAt(path: 'a.png', byteSize: 2));

    // Act
    final isSame = small == large;

    // Assert
    expect(isSame, isFalse);
  });

  test('toString names the kind, the URL and the size', () {
    // Arrange
    final media = StoredMedia.of(mediaAt(path: 'a.png', byteSize: 5));

    // Act
    final text = media.toString();

    // Assert
    expect(text, 'StoredMedia(image https://example.com/a.png, 5 bytes)');
  });
}
