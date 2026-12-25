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

import 'dart:math';

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final url = Uri.parse('https://example.com/photos/cover.JPEG?token=1');
  final key = MediaKey.of(url);

  test('the MIME type gives the extension first', () {
    // Act
    final name = MediaFileName.of(key: key, url: url, mimeType: 'video/mp4; codecs="avc1"', kind: MediaKind.video);

    // Assert
    expect(name, '${key.value}.mp4');
  });

  test('the URL gives the extension when the type does not', () {
    // Act
    final name = MediaFileName.of(key: key, url: url, mimeType: 'application/octet-stream', kind: MediaKind.image);

    // Assert
    expect(name, '${key.value}.jpeg');
  });

  group('the kind gives the extension when nothing else does', () {
    final cases = <MediaKind, String>{
      MediaKind.image: 'img',
      MediaKind.video: 'vid',
      MediaKind.audio: 'aud',
      MediaKind.document: 'doc',
      MediaKind.other: 'bin',
    };
    for (final MapEntry(key: kind, value: extension) in cases.entries) {
      test('${kind.name} is .$extension', () {
        // Act
        final name = MediaFileName.of(
          key: key,
          url: Uri.parse('https://example.com/stream'),
          mimeType: null,
          kind: kind,
        );

        // Assert
        expect(name, '${key.value}.$extension');
      });
    }
  });

  test('the partial file of a name ends with .part, and gives back the key', () {
    // Arrange
    final name = MediaFileName('${key.value}.mp4');

    // Act
    final part = name.part;

    // Assert
    expect(part, '${key.value}.mp4.part');
    expect(part.isPart, isTrue);
    expect(name.isPart, isFalse);
    expect(part.key, key);
  });

  test('the key is read back from any name the cache wrote, a file of a '
      'former version included', () {
    // Arrange
    final frame = MediaFileName('${key.value}.frame');

    // Act
    final readBack = frame.key;

    // Assert
    expect(readBack, key);
  });

  group('a URL whose path is not valid UTF-8', () {
    final hostile = <String, Uri>{
      'a byte that starts no character': Uri.parse('https://example.com/%FF.png'),
      'a character cut short': Uri.parse('https://example.com/photo%C3.png'),
      'an encoded lone surrogate': Uri(scheme: 'https', host: 'example.com', path: '/a\uD800.png'),
    };
    for (final MapEntry(key: problem, value: hostileUrl) in hostile.entries) {
      test('with $problem still gets the extension of its path', () {
        // Act
        final name = MediaFileName.of(
          key: MediaKey.of(hostileUrl),
          url: hostileUrl,
          mimeType: 'application/octet-stream',
          kind: MediaKind.image,
        );

        // Assert
        expect(name.value, '${MediaKey.of(hostileUrl).value}.png');
      });
    }
  });

  test('a name never leaves the folder, whatever the path, the query and the MIME type', () {
    // Arrange
    const pieces = [
      '..',
      '/',
      r'\',
      '%2F',
      '%2e%2e',
      '%FF',
      '\u0000',
      '\u202E',
      'e\u0301',
      '?',
      '#',
      '.png',
      '.jpg?x=.exe',
    ];
    final random = Random(162);
    String junk() => [for (var i = random.nextInt(10); i > 0; i--) pieces[random.nextInt(pieces.length)]].join();
    final names = <String>[];

    // Act
    for (var round = 0; round < 2000; round++) {
      final hostileUrl = Uri(scheme: 'https', host: 'example.com', path: '/${junk()}/${junk()}', query: junk());
      names.add(
        MediaFileName.of(
          key: MediaKey.of(hostileUrl),
          url: hostileUrl,
          mimeType: random.nextBool() ? junk() : null,
          kind: MediaKind.values[random.nextInt(MediaKind.values.length)],
        ).value,
      );
    }

    // Assert
    expect(names, everyElement(matches(RegExp(r'^[0-9a-f]{64}\.[a-z0-9]{1,5}$'))));
  });
}
