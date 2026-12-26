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

import 'package:fiber_app_network_media/src/controller/image_download_status.dart';
import 'package:fiber_app_network_media/src/download/download_progress.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/cached_image.dart';
import 'package:fiber_parity/fiber_parity.dart';
import 'package:flutter/foundation.dart';

/// Where the image of an `ImageDownloadController` is, as a screen draws
/// it: a button to download, a ring of progress, the image itself, or an
/// error with a retry.
///
/// | State | Means | Calls that change it |
/// | --- | --- | --- |
/// | [ImageDownloadIdle] | nothing asked yet | `start` |
/// | [ImageDownloadQueued] | asked, waiting for a free download slot | `pause`, `cancel` |
/// | [ImageDownloadRunning] | bytes coming, with their progress | `pause`, `cancel` |
/// | [ImageDownloadPaused] | stopped by `pause`, bytes kept when they can be | `resume`, `cancel` |
/// | [ImageDownloadCompleted] | on the device | `restart` |
/// | [ImageDownloadFailed] | stopped by an error | `retry` |
/// | [ImageDownloadCancelled] | stopped by `cancel` or the end of the cache | `retry` |
///
/// ```dart
/// switch (controller.value) {
///   ImageDownloadIdle() => DownloadButton(onPressed: controller.start),
///   ImageDownloadQueued() => const ProgressRing(null),
///   ImageDownloadRunning(:final progress) => ProgressRing(progress.fraction),
///   ImageDownloadPaused() => ResumeButton(onPressed: controller.resume),
///   ImageDownloadCompleted(:final image) => Image(image: CachedImageProvider(url: image.url)),
///   ImageDownloadFailed(:final error) => RetryButton(error, controller.retry),
///   ImageDownloadCancelled() => DownloadButton(onPressed: controller.retry),
/// }
/// ```
@immutable
sealed class ImageDownloadState {
  const ImageDownloadState();

  /// How far the download went: in [ImageDownloadRunning] and
  /// [ImageDownloadPaused], `null` in the other states.
  DownloadProgress? get progress => null;

  /// Which state this is, without its data.
  ImageDownloadStatus get status => switch (this) {
    ImageDownloadIdle() => ImageDownloadStatus.idle,
    ImageDownloadQueued() => ImageDownloadStatus.queued,
    ImageDownloadRunning() => ImageDownloadStatus.running,
    ImageDownloadPaused() => ImageDownloadStatus.paused,
    ImageDownloadCompleted() => ImageDownloadStatus.completed,
    ImageDownloadFailed() => ImageDownloadStatus.failed,
    ImageDownloadCancelled() => ImageDownloadStatus.cancelled,
  };
}

/// Nothing was asked yet: the controller waits for `start`.
final class ImageDownloadIdle extends ImageDownloadState with Parity {
  /// The state of a controller before `start`.
  const ImageDownloadIdle();

  @override
  void props(ParityProps props) {}
}

/// The image was asked and waits: for the table of the cache to open, for
/// its file to be checked, or for a download slot, as at most
/// `maxConcurrentDownloads` run at once.
final class ImageDownloadQueued extends ImageDownloadState with Parity {
  /// The state of a request not downloading yet.
  const ImageDownloadQueued();

  @override
  void props(ParityProps props) {}
}

/// The bytes of the image are coming.
final class ImageDownloadRunning extends ImageDownloadState with Parity {
  /// What was received so far, out of what the server announced, the
  /// bytes of a resumed partial file included.
  @override
  final DownloadProgress progress;

  /// The state of a download that reached [progress].
  const ImageDownloadRunning(this.progress);

  @override
  void props(ParityProps props) => props..value(name: 'progress', value: progress);
}

/// The controller paused: it waits for no byte, and its download stopped
/// unless another caller still waits for the same URL.
final class ImageDownloadPaused extends ImageDownloadState with Parity {
  /// How far the download went when it was paused.
  @override
  final DownloadProgress progress;

  /// The state of a download paused at [progress].
  const ImageDownloadPaused(this.progress);

  @override
  void props(ParityProps props) => props..value(name: 'progress', value: progress);
}

/// The image is on the device, or at its URL in a browser.
final class ImageDownloadCompleted extends ImageDownloadState with Parity {
  /// The image, with its size, its blurhash and where its bytes are.
  final CachedImage image;

  /// The state of a controller that got [image].
  const ImageDownloadCompleted(this.image);

  @override
  void props(ParityProps props) => props..value(name: 'image', value: image);
}

/// The image could not be given, for the reason of [error].
final class ImageDownloadFailed extends ImageDownloadState with Parity {
  /// Why, with its code, and the wait a server asked in `retryAfter`.
  final NetworkImageException error;

  /// The state of a download that failed with [error].
  const ImageDownloadFailed(this.error);

  @override
  void props(ParityProps props) => props..value(name: 'error', value: error);
}

/// The controller cancelled, or the cache was disposed while it waited.
final class ImageDownloadCancelled extends ImageDownloadState with Parity {
  /// The state of a cancelled download.
  const ImageDownloadCancelled();

  @override
  void props(ParityProps props) {}
}
