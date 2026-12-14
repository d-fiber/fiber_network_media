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

import 'package:fiber_app_network_media/src/download/image_version.dart';
import 'package:fiber_app_network_media/src/download/partial_download.dart';
import 'package:fiber_app_network_media/src/download/server_query.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter_test/flutter_test.dart';

final Uri _url = Uri.parse('https://example.com/clip.mp4');

PartialDownload _partialOf(ImageVersion version) => PartialDownload(
  fileName: const MediaFileName('key.mp4'),
  receivedBytes: 400,
  totalBytes: 1000,
  version: version,
  contentType: 'video/mp4',
  blurHash: null,
);

void main() {
  test('a media never seen is asked whole, with no header', () {
    // Act
    final query = ServerQuery.of(url: _url, stale: null, partial: null);

    // Assert
    expect(query, isA<WholeImageQuery>());
    expect(query.headers, isEmpty);
  });

  test('an expired media is asked with its version', () {
    // Act
    final query = ServerQuery.of(
      url: _url,
      stale: const ImageVersion(etag: '"v1"', lastModified: 'yesterday'),
      partial: null,
    );

    // Assert
    expect(query, isA<RevalidationQuery>());
    expect(query.headers, {'if-none-match': '"v1"', 'if-modified-since': 'yesterday'});
  });

  test('a paused download asks for the rest of its version', () {
    // Act
    final query = ServerQuery.of(
      url: _url,
      stale: null,
      partial: _partialOf(const ImageVersion(etag: '"v1"')),
    );

    // Assert
    expect(query, isA<ResumeQuery>());
    expect(query.headers, {'range': 'bytes=400-', 'if-range': '"v1"'});
  });

  test('a paused download of a weak version only is asked whole', () {
    // Act
    final query = ServerQuery.of(
      url: _url,
      stale: null,
      partial: _partialOf(const ImageVersion(etag: 'W/"v1"')),
    );

    // Assert
    expect(query, isA<WholeImageQuery>());
  });
}
