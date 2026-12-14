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

import 'package:fiber_app_network_media/src/controller/image_download_controller.dart';
import 'package:fiber_app_network_media/src/controller/image_download_state.dart';
import 'package:fiber_app_network_media/src/controller/image_download_status.dart';
import 'package:fiber_app_network_media/src/download/download_progress.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/cached_image.dart';
import 'package:fiber_observable/fiber_observable.dart';
import 'package:flutter/foundation.dart';

/// Starts, pauses, resumes and cancels the download of the image a
/// `NetworkImageView` shows, for a screen that lets the user choose when a
/// large image downloads.
///
/// A photo of 40 MB on a metered network is better downloaded when the
/// user asks, with a ring of progress and a pause button. Make a
/// controller, give it to the widget with `isStartedAutomatically: false`, and wire the
/// buttons to [start], [pause], [resume] and [cancel]. The controller needs
/// no URL: it drives the image of the widget it is given to, and follows
/// the new image when the widget shows another URL.
///
/// ```dart
/// late final NetworkImageViewController _controller =
///     NetworkImageViewController();
///
/// NetworkImageView(
///   url: Uri.parse('https://example.com/panorama.jpg'),
///   controller: _controller,
///   isStartedAutomatically: false,
/// );
///
/// ValueListenableBuilder<ImageDownloadState>(
///   valueListenable: _controller,
///   builder: (context, state, _) => switch (state) {
///     ImageDownloadRunning() => TextButton(
///       onPressed: _controller.pause,
///       child: const Text('Pause'),
///     ),
///     ImageDownloadPaused() => TextButton(
///       onPressed: _controller.resume,
///       child: const Text('Resume'),
///     ),
///     _ => TextButton(onPressed: _controller.start, child: const Text('Download')),
///   },
/// );
/// ```
///
/// Its [value] is an [ImageDownloadState]: idle, queued, running with its
/// progress, paused, completed with the image, failed with the error, or
/// cancelled. A `ValueListenableBuilder` draws it, and a ViewModel reads
/// [value] and follows [stream]. Each part of the state is also an
/// observable of its own, to follow only what a screen needs: [status],
/// [progress], [image], [error] and [isAttached].
///
/// ```dart
/// _controller.progress.stream.listen((progress) {
///   ring.fraction = progress?.fraction ?? 0;
/// });
/// ```
///
/// No call ever throws: a call that does not apply does nothing and
/// returns `false`, as [pause] on a completed download, or any call while
/// no widget shows the controller.
///
/// A controller drives one widget at a time: a second widget given the
/// same controller draws an error of code `invalidOptions`. When the widget
/// leaves the screen, its download stops unless another widget waits for
/// the same URL, and the controller is idle again. Dispose it with the
/// screen that made it.
final class NetworkImageViewController extends ChangeNotifier
    implements ValueListenable<ImageDownloadState>, Observable<ImageDownloadState> {
  final ObservableObject<ImageDownloadState> _state = ObservableObject<ImageDownloadState>(
    value: const ImageDownloadIdle(),
  );
  final ObservableEnum<ImageDownloadStatus> _status = ObservableEnum<ImageDownloadStatus>(
    value: ImageDownloadStatus.idle,
    values: ImageDownloadStatus.values,
  );
  final ObservableObjectOrNull<DownloadProgress> _progress = ObservableObjectOrNull<DownloadProgress>();
  final ObservableObjectOrNull<CachedImage> _image = ObservableObjectOrNull<CachedImage>();
  final ObservableObjectOrNull<NetworkImageException> _error = ObservableObjectOrNull<NetworkImageException>();
  final ObservableBoolean _isAttached = ObservableBoolean();
  ImageDownloadController? _download;
  bool _isDisposed = false;

  /// A controller for the `NetworkImageView` it is given to.
  NetworkImageViewController();

  /// Where the image of the widget is now, idle while no widget shows this
  /// controller.
  @override
  ImageDownloadState get value => _state.value;

  /// The state now, then each change of [value], until [dispose].
  ///
  /// ```dart
  /// controller.stream.listen((state) => log.images.downloadChanged(state: '$state'));
  /// ```
  @override
  Stream<ImageDownloadState> get stream => _state.stream;

  /// Where the download is, without the data of its state: idle, queued,
  /// running, paused, completed, failed or cancelled.
  Observable<ImageDownloadStatus> get status => _status.toObservable();

  /// How far the download went, while it runs or is paused, `null`
  /// otherwise.
  Observable<DownloadProgress?> get progress => _progress.toObservable();

  /// The image once it is on the device, `null` until then.
  Observable<CachedImage?> get image => _image.toObservable();

  /// Why the download failed, `null` unless it failed.
  Observable<NetworkImageException?> get error => _error.toObservable();

  /// Whether a widget shows this controller now: every call does nothing
  /// while it is `false`.
  Observable<bool> get isAttached => _isAttached.toObservable();

  /// Whether [dispose] was called: every call then does nothing.
  bool get isDisposed => _isDisposed;

  /// Starts the download: from idle, and again after a failure or a
  /// cancellation; from a pause, it resumes. An image kept on the device
  /// and fresh completes at once, without the network.
  ///
  /// Returns `false`, and does nothing, while the image is queued, running
  /// or completed, or while no widget shows this controller.
  bool start() => _download?.start() ?? false;

  /// Stops waiting for the image, keeping the bytes received for [resume]
  /// when the server can send the rest.
  ///
  /// Returns `false`, and does nothing, unless the image is queued or
  /// running.
  bool pause() => _download?.pause() ?? false;

  /// Goes on from a pause, from the bytes kept when there are some.
  ///
  /// Returns `false`, and does nothing, unless the image is paused.
  bool resume() => _download?.resume() ?? false;

  /// Stops for good: the bytes kept for a resume are deleted. [retry] or
  /// [start] begins again.
  ///
  /// Returns `false`, and does nothing, unless the image is queued,
  /// running or paused.
  bool cancel() => _download?.cancel() ?? false;

  /// Starts again after a failure or a cancellation. A server that sent
  /// `Retry-After` asked to wait `NetworkImageException.retryAfter` first.
  ///
  /// Returns `false`, and does nothing, in any other state.
  bool retry() => _download?.retry() ?? false;

  /// Drops the bytes of a pause and starts again from the first byte. An
  /// image already completed is given again from the device:
  /// `NetworkImageCache.remove` deletes it first to download it again.
  ///
  /// Returns `false` while no widget shows this controller.
  bool restart() => _download?.restart() ?? false;

  /// Lets [download] be driven through this controller, as the widget that
  /// shows it does.
  ///
  /// Returns `false`, and changes nothing, when another download is
  /// already attached or after [dispose].
  @internal
  bool attach(ImageDownloadController download) {
    if (_isDisposed || _download != null) return false;
    _download = download;
    _isAttached.value = true;
    download.addListener(_follow);
    _follow();
    return true;
  }

  /// Stops driving [download], and goes back to idle. Does nothing when
  /// [download] is not the one attached.
  @internal
  void detach(ImageDownloadController download) {
    if (!identical(download, _download)) return;
    download.removeListener(_follow);
    _download = null;
    _isAttached.value = false;
    _set(const ImageDownloadIdle());
  }

  /// Stops following the widget. The widget keeps drawing its image, and
  /// its download goes on until it leaves the screen.
  @override
  void dispose() {
    if (_isDisposed) return;
    if (_download case final download?) {
      detach(download);
    }
    _isDisposed = true;
    for (final observable in <MutableObservable<Object?>>[_state, _status, _progress, _image, _error, _isAttached]) {
      unawaited(observable.close());
    }
    super.dispose();
  }

  void _follow() {
    if (_download case final download?) {
      _set(download.value);
    }
  }

  void _set(ImageDownloadState state) {
    if (_isDisposed || state == value) return;
    _state.value = state;
    _status.value = state.status;
    _progress.value = state.progress;
    _image.value = switch (state) {
      ImageDownloadCompleted(:final image) => image,
      _ => null,
    };
    _error.value = switch (state) {
      ImageDownloadFailed(:final error) => error,
      _ => null,
    };
    notifyListeners();
  }
}
