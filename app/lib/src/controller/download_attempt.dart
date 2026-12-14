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
import 'package:fiber_app_network_media/src/cache/network_image_cache.dart';
import 'package:fiber_app_network_media/src/download/download_progress.dart';
import 'package:fiber_app_network_media/src/download/image_download.dart';
import 'package:flutter/foundation.dart';

/// One try of a controller to get its image, from a call to `start` to its
/// completion, its failure, or its stop.
///
/// A controller makes a new attempt for each `start`, `resume`, `retry` or
/// `restart`, and stops the previous one: an answer of a stopped attempt
/// arrives late and is ignored, since the controller compares it with its
/// current attempt.
@internal
final class DownloadAttempt {
  /// The cache the attempt waits on.
  final NetworkImageCache cache;

  /// Lets the attempt leave the download it waits for.
  final ImageCancellation cancellation = ImageCancellation();
  StreamSubscription<DownloadProgress>? _following;

  /// An attempt on [cache].
  DownloadAttempt(this.cache);

  /// Follows the progress of [download], calling [onProgress] with the
  /// last progress given, then after each chunk.
  void follow({required ImageDownload download, required ValueChanged<DownloadProgress> onProgress}) {
    unawaited(_following?.cancel());
    _following = download.progress.listen(onProgress);
    if (download.latest case final latest?) {
      onProgress(latest);
    }
  }

  /// Leaves the download, which stops when nobody else waits for it.
  void stop() {
    unawaited(_following?.cancel());
    _following = null;
    cancellation.cancel();
  }
}
