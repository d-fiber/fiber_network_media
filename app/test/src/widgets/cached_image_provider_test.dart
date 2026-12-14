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

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final url = Uri.parse('https://example.com/a.png');

  test('two providers of the same URL and scale are one cache key', () {
    // Arrange
    final first = CachedImageProvider(url: url, scale: 2);
    final second = CachedImageProvider(url: Uri.parse('https://example.com/a.png'), scale: 2);

    // Act
    final keys = {first, second};

    // Assert
    expect(first, second);
    expect(first.hashCode, second.hashCode);
    expect(keys, hasLength(1));
  });

  test('the scale is part of the key', () {
    // Arrange
    final single = CachedImageProvider(url: url);
    final doubled = CachedImageProvider(url: url, scale: 2);

    // Act
    final isSame = single == doubled;

    // Assert
    expect(isSame, isFalse);
  });

  test('the URL is part of the key', () {
    // Arrange
    final a = CachedImageProvider(url: url);
    final b = CachedImageProvider(url: Uri.parse('https://example.com/b.png'));

    // Act
    final isSame = a == b;

    // Assert
    expect(isSame, isFalse);
  });

  test('a scale of NaN equals itself, so its image is found again', () {
    // Arrange
    final provider = CachedImageProvider(url: url, scale: double.nan);
    final other = CachedImageProvider(url: url, scale: double.nan);

    // Act
    final keys = {provider, other};

    // Assert
    expect(provider == provider, isTrue);
    expect(provider, other);
    expect(keys, hasLength(1));
  });

  test('obtainKey gives the provider itself, at once', () {
    // Arrange
    final provider = CachedImageProvider(url: url, scale: 3);
    CachedImageProvider? key;

    // Act
    provider.obtainKey(ImageConfiguration.empty).then((value) => key = value);

    // Assert
    expect(key, same(provider));
    expect(key, CachedImageProvider(url: url, scale: 3));
  });

  test('toString names the URL and the scale', () {
    // Arrange
    final provider = CachedImageProvider(url: url, scale: 2);

    // Act
    final text = provider.toString();

    // Assert
    expect(text, 'CachedImageProvider(https://example.com/a.png, scale: 2.0)');
  });
}
