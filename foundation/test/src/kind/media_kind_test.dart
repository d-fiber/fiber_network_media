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

void main() {
  group('the MIME type tells the kind', () {
    final cases = <String, MediaKind>{
      'image/png': MediaKind.image,
      'IMAGE/JPEG; charset=binary': MediaKind.image,
      'video/mp4; codecs="avc1"': MediaKind.video,
      'audio/mpeg': MediaKind.audio,
      'application/pdf': MediaKind.document,
      'text/plain': MediaKind.document,
      'application/octet-stream': MediaKind.other,
    };
    for (final MapEntry(key: type, value: kind) in cases.entries) {
      test('$type is ${kind.name}', () {
        // Act
        final read = MediaKind.ofMimeType(type);

        // Assert
        expect(read, kind);
      });
    }
  });

  test('no MIME type is other', () {
    // Act
    final read = MediaKind.ofMimeType(null);

    // Assert
    expect(read, MediaKind.other);
  });

  group('the extension of the URL tells the kind', () {
    final cases = <String, MediaKind>{
      'cover.JPG': MediaKind.image,
      'clip.webm': MediaKind.video,
      'song.flac': MediaKind.audio,
      'terms.pdf': MediaKind.document,
      'archive.zip': MediaKind.other,
      'avatar': MediaKind.other,
    };
    for (final MapEntry(key: path, value: kind) in cases.entries) {
      test('$path is ${kind.name}', () {
        // Act
        final read = MediaKind.ofUrl(Uri.parse('https://example.com/$path'));

        // Assert
        expect(read, kind);
      });
    }
  });

  test('the type comes before the extension, which fills in for an unknown '
      'type', () {
    // Arrange
    final url = Uri.parse('https://example.com/clip.mp4');

    // Act
    final byType = MediaKind.of(mimeType: 'audio/mp4', url: url);
    final byUrl = MediaKind.of(mimeType: 'application/octet-stream', url: url);

    // Assert
    expect(byType, MediaKind.audio);
    expect(byUrl, MediaKind.video);
  });

  test('the kind of a URL whose path is not valid UTF-8 is read from its extension', () {
    // Arrange
    final hostileUrl = Uri.parse('https://example.com/photo%C3.jpg');

    // Act
    final kind = MediaKind.of(mimeType: null, url: hostileUrl);

    // Assert
    expect(kind, MediaKind.image);
  });
}
