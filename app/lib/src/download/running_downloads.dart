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

import 'package:fiber_app_network_media/src/cache/image_cancellation.dart';
import 'package:fiber_app_network_media/src/cache/image_request.dart';
import 'package:fiber_app_network_media/src/download/image_download.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:meta/meta.dart';

/// The downloads that run now, one per image, so that an image asked while
/// it downloads waits for the same download.
@internal
final class RunningDownloads {
  final Map<MediaKey, ImageDownload> _downloads = {};

  /// Whether a download of [key] runs.
  bool isRunning(MediaKey key) => _downloads.containsKey(key);

  /// Whether [fileName] belongs to an image that downloads now.
  bool writes(MediaFileName fileName) => _downloads.containsKey(fileName.key);

  /// The download of [key] that runs, `null` when none does.
  ImageDownload? of(MediaKey key) => _downloads[key];

  /// The download of [request] a caller can wait for, `null` when none
  /// runs.
  ///
  /// A download that stops because its last caller left still runs for a
  /// moment: a caller that comes then waits for its end, and starts a new
  /// one, instead of sharing its cancellation. Throws a
  /// `NetworkImageException` of code `cancelled` once [cancellation] gave
  /// up.
  Future<ImageDownload?> joinable({required ImageRequest request, required ImageCancellation? cancellation}) async {
    while (true) {
      if (cancellation != null && cancellation.isCancelled) {
        throw NetworkImageException.cancelled(request.url);
      }
      final running = _downloads[request.key];
      if (running == null || !running.isAborted) return running;
      await running.settled;
    }
  }

  /// Starts the download of [request] with [work], which this registry
  /// forgets as soon as the work ends.
  ImageDownload start({required ImageRequest request, required DownloadWork work}) {
    final download = ImageDownload(
      request: request,
      work: (download) async {
        try {
          return await work(download);
        } finally {
          if (identical(_downloads[request.key], download)) {
            _downloads.remove(request.key);
          }
          download.close();
        }
      },
    );
    return _downloads[request.key] = download;
  }

  /// Every download that runs now: `all.stop()` stops them.
  RunningDownloadSelection get all => RunningDownloadSelection(_downloads.values.toList());
}

/// Downloads that run, chosen by `RunningDownloads.all`.
@internal
final class RunningDownloadSelection {
  final List<ImageDownload> _downloads;

  /// The selection of [_downloads].
  const RunningDownloadSelection(this._downloads);

  /// Stops the selected downloads, and completes once each one ended.
  Future<void> stop() async {
    for (final download in _downloads) {
      download.abort();
    }
    await Future.wait(_downloads.map((download) => download.settled).toList());
  }
}
