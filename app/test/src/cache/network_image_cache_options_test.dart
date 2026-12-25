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
import 'package:flutter_test/flutter_test.dart';

Matcher _refused(NetworkImageErrorCode code) =>
    throwsA(isA<NetworkImageException>().having((error) => error.code, 'code', code));

void main() {
  tearDown(() async {
    await NetworkImageCache.dispose();
    NetworkImageCache.configure();
  });

  test('the defaults keep a media 30 days and 500 MB in all', () {
    // Act
    const options = NetworkImageCacheOptions();

    // Assert
    expect(options.ttl, const Duration(days: 30));
    expect(options.maxBytes, 500000000);
    expect(options.maxConcurrentDownloads, 6);
    expect(options.timeout, const Duration(seconds: 30));
    expect(options.blurHashHeader, isNull);
  });

  test('a cache never configured starts with the defaults', () {
    // Act
    NetworkImageCache.initialize();

    // Assert
    final options = NetworkImageCache.instance.options;
    expect(options.ttl, NetworkImageCacheOptions.defaultTtl);
    expect(options.maxBytes, NetworkImageCacheOptions.defaultMaxBytes);
    expect(options.headers, isEmpty);
  });

  test('the cache starts with the options of configure', () {
    // Arrange
    NetworkImageCache.configure(
      ttl: const Duration(days: 7),
      maxBytes: 200000000,
      maxConcurrentDownloads: 2,
      timeout: const Duration(seconds: 5),
      headers: const {'Authorization': 'Bearer token'},
      blurHashHeader: 'x-blurhash',
    );

    // Act
    NetworkImageCache.initialize();

    // Assert
    final options = NetworkImageCache.instance.options;
    expect(options.ttl, const Duration(days: 7));
    expect(options.maxBytes, 200000000);
    expect(options.maxConcurrentDownloads, 2);
    expect(options.timeout, const Duration(seconds: 5));
    expect(options.headers, {'Authorization': 'Bearer token'});
    expect(options.blurHashHeader, 'x-blurhash');
  });

  test('configure while the cache runs is refused and changes nothing', () {
    // Arrange
    NetworkImageCache.configure(ttl: const Duration(days: 2));
    NetworkImageCache.initialize();

    // Act
    void configure() => NetworkImageCache.configure(ttl: const Duration(days: 9));

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.alreadyInitialized));
    expect(NetworkImageCache.instance.options.ttl, const Duration(days: 2));
  });

  test('configure after dispose applies to the next start', () async {
    // Arrange
    NetworkImageCache.initialize();
    await NetworkImageCache.dispose();

    // Act
    NetworkImageCache.configure(ttl: const Duration(days: 9));
    NetworkImageCache.initialize();

    // Assert
    expect(NetworkImageCache.instance.options.ttl, const Duration(days: 9));
  });

  test('the options of configure stay for every later start', () async {
    // Arrange
    NetworkImageCache.configure(ttl: const Duration(days: 3));
    NetworkImageCache.initialize();
    await NetworkImageCache.dispose();

    // Act
    NetworkImageCache.initialize();

    // Assert
    expect(NetworkImageCache.instance.options.ttl, const Duration(days: 3));
  });

  test('a time to live of zero is refused, and the options stay', () {
    // Arrange
    NetworkImageCache.configure(ttl: const Duration(days: 4));

    // Act
    void configure() => NetworkImageCache.configure(ttl: Duration.zero);

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.invalidOptions));
    NetworkImageCache.initialize();
    expect(NetworkImageCache.instance.options.ttl, const Duration(days: 4));
  });

  test('a ttl past the last date a DateTime holds is refused', () {
    // Act
    void configure() => NetworkImageCache.configure(ttl: const Duration(days: 99990000));

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.invalidOptions));
  });

  test('a ttl of the largest Duration is refused, not wrapped to a past date', () {
    // Act
    void configure() => NetworkImageCache.configure(ttl: const Duration(microseconds: 0x7FFFFFFFFFFFFFFF));

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.invalidOptions));
  });

  test('a size of zero is refused', () {
    // Act
    void configure() => NetworkImageCache.configure(maxBytes: 0);

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.invalidOptions));
  });

  test('no download at once is refused', () {
    // Act
    void configure() => NetworkImageCache.configure(maxConcurrentDownloads: 0);

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.invalidOptions));
  });

  test('a timeout of zero is refused', () {
    // Act
    void configure() => NetworkImageCache.configure(timeout: Duration.zero);

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.invalidOptions));
  });

  test('initialize twice keeps the cache of the first call', () {
    // Arrange
    NetworkImageCache.initialize();
    final first = NetworkImageCache.instance;

    // Act
    NetworkImageCache.initialize();

    // Assert
    expect(NetworkImageCache.instance, same(first));
  });

  test('dispose empties the instance', () async {
    // Arrange
    NetworkImageCache.initialize();

    // Act
    await NetworkImageCache.dispose();

    // Assert
    expect(NetworkImageCache.isInitialized.value, isFalse);
  });

  test('a most bytes per image of zero is refused', () {
    // Act
    void configure() => NetworkImageCache.configure(maxImageBytes: 0);

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.invalidOptions));
  });

  test('a total timeout of zero is refused', () {
    // Act
    void configure() => NetworkImageCache.configure(totalTimeout: Duration.zero);

    // Assert
    expect(configure, _refused(NetworkImageErrorCode.invalidOptions));
  });

  test('no most bytes per image and no total timeout by default', () {
    // Act
    const options = NetworkImageCacheOptions();

    // Assert
    expect(options.maxImageBytes, isNull);
    expect(options.totalTimeout, isNull);
  });
}
