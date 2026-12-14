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

import 'dart:async';

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/cache/image_request.dart';
import 'package:fiber_app_network_media/src/download/image_download.dart';
import 'package:flutter_test/flutter_test.dart';

final Uri _url = Uri.parse('https://example.com/a.png');

ImageRequest _request() => ImageRequest(url: _url, ttl: const Duration(days: 1), blurHash: null);

CachedImage _image() => CachedImage(
  url: _url,
  location: RemoteImage(_url),
  byteSize: 0,
  createdAt: DateTime.utc(2026),
  expiresAt: DateTime.utc(2027),
);

final class _DownloadInAnotherZone {
  late final Completer<CachedImage> work;
  late final ImageDownload download;

  _DownloadInAnotherZone() {
    runZonedGuarded(() {
      work = Completer<CachedImage>();
      download = ImageDownload(request: _request(), work: (_) => work.future);
    }, (error, stackTrace) {});
  }
}

void main() {
  test('a failed download is heard as ended from another error zone', () async {
    // Arrange
    final inAnotherZone = _DownloadInAnotherZone();

    // Act
    inAnotherZone.work.completeError(const NetworkImageException.notInitialized());

    // Assert
    await expectLater(inAnotherZone.download.settled.timeout(const Duration(seconds: 2)), completes);
  });

  test('a caller of another error zone gets the failure of the download', () async {
    // Arrange
    final inAnotherZone = _DownloadInAnotherZone();
    final waiting = inAnotherZone.download.wait();

    // Act
    inAnotherZone.work.completeError(const NetworkImageException.notInitialized());

    // Assert
    await expectLater(waiting.timeout(const Duration(seconds: 2)), throwsA(isA<NetworkImageException>()));
  });

  test('every caller gets the media of the one download', () async {
    // Arrange
    final work = Completer<CachedImage>();
    final download = ImageDownload(request: _request(), work: (_) => work.future);
    final first = download.wait();
    final second = download.wait(ImageCancellation());

    // Act
    work.complete(_image());

    // Assert
    expect(await first, _image());
    expect(await second, _image());
  });

  test('the download stops once its last caller left', () async {
    // Arrange
    final download = ImageDownload(request: _request(), work: (download) => Completer<CachedImage>().future);
    final first = ImageCancellation();
    final second = ImageCancellation();
    final waits = [download.wait(first), download.wait(second)];

    // Act
    first.cancel();
    await pumpEventQueue();
    final isAbortedWithOneLeft = download.isAborted;
    second.cancel();
    await pumpEventQueue();

    // Assert
    expect(isAbortedWithOneLeft, isFalse);
    expect(download.isAborted, isTrue);
    for (final wait in waits) {
      await expectLater(wait, throwsA(isA<NetworkImageException>()));
    }
  });
}
