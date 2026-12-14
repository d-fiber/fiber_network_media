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

import 'package:fiber_app_network_media/src/cache/image_request.dart';
import 'package:fiber_app_network_media/src/cache/network_image_cache.dart';
import 'package:fiber_app_network_media/src/controller/cache_reservation.dart';
import 'package:fiber_app_network_media/src/controller/download_attempt.dart';
import 'package:fiber_app_network_media/src/controller/image_download_state.dart';
import 'package:fiber_app_network_media/src/download/download_progress.dart';
import 'package:fiber_app_network_media/src/download/image_download.dart';
import 'package:fiber_app_network_media/src/errors/network_image_error_code.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_app_network_media/src/image/cached_image.dart';
import 'package:fiber_observable/fiber_observable.dart';
import 'package:flutter/foundation.dart';

/// Starts, pauses, resumes and cancels the download of the image at one
/// URL, and tells where it is, without any widget: for a service that
/// downloads ahead of a screen, or a test.
///
/// To let the user drive the image a `NetworkImageView` shows, give the
/// widget a `NetworkImageViewController` instead: it needs no URL.
///
/// Its [value] is an [ImageDownloadState]: idle, queued, running with its
/// progress, paused, completed with the image, failed with the error, or
/// cancelled. It is an [Observable], so a ViewModel or a service reads
/// [value] and follows [stream], which gives the state now, then each
/// change. It is also a `ValueListenable`, so a `ValueListenableBuilder`
/// or a `ListenableBuilder` draws it, rebuilt in the same frame as the
/// change. No call ever throws: a call that does not apply to the state
/// does nothing and returns `false`, as [pause] on a completed download.
///
/// A pause stops the download, and keeps the bytes received when the
/// server can send the rest (`Accept-Ranges: bytes`, a strong `ETag` or a
/// `Last-Modified`, no `Content-Encoding`): [resume] then asks for the
/// rest with `Range` and `If-Range`, and starts again from the first byte
/// when the server sends the whole image, because it ignores ranges or
/// the image changed. The bytes kept live as long as the cache: the next
/// launch deletes them.
///
/// Several controllers and widgets of one URL share one download. A
/// controller that pauses or cancels only leaves it: the download goes on
/// while another one waits for it, pauses when the ones left all paused,
/// and stops, its bytes deleted, when they all cancelled.
///
/// A controller follows one URL for its whole life. To follow another URL,
/// make another controller.
///
/// ```dart
/// final controller = ImageDownloadController(
///   url: Uri.parse('https://example.com/panorama.jpg'),
/// );
///
/// ValueListenableBuilder<ImageDownloadState>(
///   valueListenable: controller,
///   builder: (context, state, _) => switch (state) {
///     ImageDownloadRunning(:final progress) => TextButton(
///       onPressed: controller.pause,
///       child: Text('${((progress.fraction ?? 0) * 100).round()} %'),
///     ),
///     ImageDownloadPaused() => TextButton(
///       onPressed: controller.resume,
///       child: const Text('Resume'),
///     ),
///     _ => TextButton(onPressed: controller.start, child: const Text('Download')),
///   },
/// );
/// ```
///
/// Dispose it when it is no longer needed: a download it alone waits for
/// then stops, and the bytes it kept are deleted.
final class ImageDownloadController extends ChangeNotifier
    implements ValueListenable<ImageDownloadState>, Observable<ImageDownloadState> {
  /// The URL of the image, `http` or `https`.
  final Uri url;

  /// How long the image is kept once downloaded, the time to live of the
  /// options when `null`.
  final Duration? ttl;

  /// The blurhash the app knows for the image, kept in place of computing
  /// one.
  final BlurHash? blurHash;
  final ObservableObject<ImageDownloadState> _state = ObservableObject<ImageDownloadState>(
    value: const ImageDownloadIdle(),
  );
  DownloadAttempt? _attempt;
  PartialClaim? _partialClaim;
  ImageHold? _hold;
  bool _isDisposed = false;

  /// The controller of the image at [url], kept for [ttl] (the time to
  /// live of the options when `null`), whose blurhash is [blurHash] when
  /// the app knows it, on `NetworkImageCache.instance` as it is when the
  /// download starts.
  ImageDownloadController({required this.url, this.ttl, this.blurHash});

  /// Where the image is now.
  @override
  ImageDownloadState get value => _state.value;

  /// The state now, then each change of [value], until [dispose].
  ///
  /// It can be listened to any number of times, each listener getting the
  /// state at the time it listens first:
  ///
  /// ```dart
  /// controller.stream.listen((state) => log.images.downloadChanged(state: '$state'));
  /// ```
  @override
  Stream<ImageDownloadState> get stream => _state.stream;

  /// How far the download went, while it runs or is paused, `null`
  /// otherwise.
  DownloadProgress? get progress => value.progress;

  /// Whether [dispose] was called: every call then does nothing.
  bool get isDisposed => _isDisposed;

  /// The cache started now, `null` when none is.
  NetworkImageCache? get _cache => NetworkImageCache.isInitialized.value ? NetworkImageCache.instance : null;

  /// Starts the download: from idle, and again after a failure or a
  /// cancellation, as [retry] does; from a pause, it resumes. An image
  /// kept on the device and fresh completes at once, without the network.
  ///
  /// Returns `false`, and does nothing, while the image is queued, running
  /// or completed, or after [dispose].
  bool start() => value.isStartable && _begin();

  /// Stops waiting for the image, keeping the bytes received for [resume]
  /// when the server can send the rest. The download itself goes on while
  /// another controller or widget waits for the same URL.
  ///
  /// Returns `false`, and does nothing, unless the image is queued or
  /// running.
  bool pause() {
    final progress = value.pausableProgress;
    if (_isDisposed || progress == null) return false;
    if (_attempt case final attempt? when _partialClaim == null) {
      _partialClaim = PartialClaim(cache: attempt.cache, url: url);
    }
    _stopAttempt();
    _set(ImageDownloadPaused(progress));
    return true;
  }

  /// Goes on from a pause, from the bytes kept when there are some, from
  /// the first byte otherwise.
  ///
  /// Returns `false`, and does nothing, unless the image is paused.
  bool resume() => value is ImageDownloadPaused && _begin();

  /// Stops for good: the bytes kept for a resume are deleted, and the
  /// download stops when nobody else waits for it. [retry] starts again.
  ///
  /// Returns `false`, and does nothing, unless the image is queued,
  /// running or paused.
  bool cancel() {
    if (_isDisposed || !value.isCancellable) return false;
    _stopAttempt();
    _releasePartialClaim();
    _set(const ImageDownloadCancelled());
    return true;
  }

  /// Starts again after a failure or a cancellation. A server that sent
  /// `Retry-After` asked to wait `NetworkImageException.retryAfter` first.
  ///
  /// Returns `false`, and does nothing, in any other state.
  bool retry() => value.isRetryable && _begin();

  /// Drops what this controller holds, the bytes of a pause included, and
  /// starts again from the first byte. An image already completed is given
  /// again from the device: `NetworkImageCache.remove` deletes it first to
  /// download it again.
  ///
  /// Returns `false` only after [dispose].
  bool restart() {
    if (_isDisposed) return false;
    _stopAttempt();
    _releasePartialClaim();
    _releaseHold();
    return _begin();
  }

  /// Looks the image up on the device, without the network: when it is
  /// kept and fresh, the controller completes with it, as a widget with
  /// `isStartedAutomatically: false` shows an image seen before.
  ///
  /// Gives `true` when it completed, `false` when the image is not on the
  /// device, the controller is not idle, or the cache is not started.
  Future<bool> lookUp() async {
    final cache = _cache;
    if (!_isIdle || cache == null) return false;
    final CachedImage? image;
    try {
      image = await cache.lookUp(url);
    } on NetworkImageException {
      return false;
    }
    if (!_isIdle || image == null) return false;
    _holdIn(cache);
    _set(ImageDownloadCompleted(image));
    return true;
  }

  /// Stops listening: a download only this controller waits for stops,
  /// and the bytes it kept are deleted. Every call after it does nothing.
  @override
  void dispose() {
    if (_isDisposed) return;
    _stopAttempt();
    _releasePartialClaim();
    _releaseHold();
    _isDisposed = true;
    unawaited(_state.close());
    super.dispose();
  }

  bool get _isIdle => !_isDisposed && value is ImageDownloadIdle;

  bool _begin() {
    if (_isDisposed) return false;
    _stopAttempt();
    final cache = _cache;
    if (cache == null) {
      _set(const ImageDownloadFailed(NetworkImageException.notInitialized()));
      return true;
    }
    final attempt = _attempt = DownloadAttempt(cache);
    _set(const ImageDownloadQueued());
    unawaited(
      cache
          .follow(
            request: ImageRequest(url: url, ttl: ttl ?? cache.options.ttl, blurHash: blurHash),
            cancellation: attempt.cancellation,
            onJoined: (download) => _follow(download: download, attempt: attempt),
          )
          .then(
            (image) => _complete(image: image, attempt: attempt),
            onError: (Object error, StackTrace stackTrace) =>
                _fail(error: error, stackTrace: stackTrace, attempt: attempt),
          ),
    );
    return true;
  }

  void _follow({required ImageDownload download, required DownloadAttempt attempt}) {
    if (!identical(attempt, _attempt)) return;
    _releasePartialClaim();
    attempt.follow(
      download: download,
      onProgress: (progress) {
        if (identical(attempt, _attempt)) {
          _set(ImageDownloadRunning(progress));
        }
      },
    );
  }

  void _complete({required CachedImage image, required DownloadAttempt attempt}) {
    if (!identical(attempt, _attempt)) return;
    _stopAttempt();
    _releasePartialClaim();
    _holdIn(attempt.cache);
    _set(ImageDownloadCompleted(image));
  }

  void _fail({required Object error, required StackTrace stackTrace, required DownloadAttempt attempt}) {
    if (!identical(attempt, _attempt)) return;
    _stopAttempt();
    _releasePartialClaim();
    _set(switch (error) {
      NetworkImageException(code: NetworkImageErrorCode.cancelled) => const ImageDownloadCancelled(),
      final NetworkImageException error => ImageDownloadFailed(error),
      _ => ImageDownloadFailed(NetworkImageException.network(url: url, cause: error, causeStackTrace: stackTrace)),
    });
  }

  void _stopAttempt() {
    _attempt?.stop();
    _attempt = null;
  }

  void _releasePartialClaim() {
    _partialClaim?.release();
    _partialClaim = null;
  }

  void _holdIn(NetworkImageCache cache) {
    _releaseHold();
    _hold = ImageHold(cache: cache, url: url);
  }

  void _releaseHold() {
    _hold?.release();
    _hold = null;
  }

  void _set(ImageDownloadState state) {
    if (_isDisposed || state == value) return;
    _state.value = state;
    notifyListeners();
  }
}

/// Which calls of the controller apply to each state.
extension on ImageDownloadState {
  bool get isStartable => switch (this) {
    ImageDownloadIdle() || ImageDownloadFailed() || ImageDownloadCancelled() || ImageDownloadPaused() => true,
    ImageDownloadQueued() || ImageDownloadRunning() || ImageDownloadCompleted() => false,
  };

  bool get isCancellable => switch (this) {
    ImageDownloadQueued() || ImageDownloadRunning() || ImageDownloadPaused() => true,
    _ => false,
  };

  bool get isRetryable => this is ImageDownloadFailed || this is ImageDownloadCancelled;

  /// The progress a pause keeps: nothing yet while queued, the progress
  /// reached while running, `null` when a pause does not apply.
  DownloadProgress? get pausableProgress => switch (this) {
    ImageDownloadQueued() => ImageDownload.nothingReceived,
    ImageDownloadRunning(:final progress) => progress,
    _ => null,
  };
}
