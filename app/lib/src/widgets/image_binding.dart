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

import 'package:fiber_app_network_media/src/cache/network_image_cache.dart';
import 'package:fiber_app_network_media/src/controller/image_download_controller.dart';
import 'package:fiber_app_network_media/src/controller/image_download_state.dart';
import 'package:fiber_app_network_media/src/controller/network_image_view_controller.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/cached_image.dart';
import 'package:fiber_app_network_media/src/widgets/image_view_source.dart';
import 'package:flutter/foundation.dart';

/// The download behind a `NetworkImageView`, owned by the widget and
/// disposed with it, driven through the `NetworkImageViewController` the
/// app gave when there is one.
///
/// With `isStartedAutomatically`, an idle controller starts at once. Without it, the
/// widget never reaches the network by itself: the controller only looks
/// the image up on the device, and completes when it is kept and fresh,
/// so that an image seen before is still drawn.
///
/// The widget is told of a change of the kind of state only, not of each
/// chunk of a download, so that a list of images rebuilds a few times per
/// image.
@internal
final class ImageBinding {
  /// Rebuilds the widget.
  final VoidCallback onChanged;
  ImageDownloadController? _controller;
  NetworkImageViewController? _viewController;
  NetworkImageException? _misuse;
  CachedImage? _peeked;
  Type _shown = ImageDownloadIdle;

  /// The binding of a widget, calling [onChanged] after each change worth
  /// a new build.
  ImageBinding(this.onChanged);

  /// The state of the controller, idle without one.
  ImageDownloadState get state => _controller?.value ?? const ImageDownloadIdle();

  /// What the widget draws as an error: a controller already driving
  /// another widget, or the failure of the download.
  NetworkImageException? get error => switch (state) {
    ImageDownloadFailed(:final error) => error,
    _ => _misuse,
  };

  /// The image completed, else the one the table held when the widget was
  /// built, to draw its blurhash and its size in the first frame.
  CachedImage? get known => switch (state) {
    ImageDownloadCompleted(:final image) => image,
    _ => _peeked,
  };

  /// The image the table held when the widget was built, `null` when it
  /// held none or the table was not open yet.
  CachedImage? get peeked => _peeked;

  /// Makes the download of [source], hands it to the controller of the
  /// app, and starts it or looks it up.
  void attach(ImageViewSource source) {
    _peeked = NetworkImageCache.isInitialized.value ? NetworkImageCache.instance.peek(source.url) : null;
    final controller = ImageDownloadController(url: source.url, ttl: source.ttl, blurHash: source.blurHash);
    final given = source.controller;
    if (given != null && !given.isDisposed && !given.attach(controller)) {
      controller.dispose();
      _misuse = const NetworkImageException.controllerInUse();
      return;
    }
    _controller = controller;
    _viewController = given;
    _wake(controller: controller, isStartedAutomatically: source.isStartedAutomatically);
    _shown = controller.value.runtimeType;
    controller.addListener(_changed);
  }

  /// Follows the change from [old] to [now]: another URL or controller
  /// binds again, and `isStartedAutomatically` turned on starts an idle controller.
  void update({required ImageViewSource old, required ImageViewSource now}) {
    if (old.url != now.url || old.controller != now.controller) {
      detach();
      attach(now);
      return;
    }
    final controller = _controller;
    if (controller != null &&
        !old.isStartedAutomatically &&
        now.isStartedAutomatically &&
        controller.value is ImageDownloadIdle) {
      controller.start();
      _shown = controller.value.runtimeType;
    }
  }

  /// Stops listening, hands the controller of the app back to idle, and
  /// disposes the download, which stops when nobody else waits for it.
  void detach() {
    final controller = _controller;
    _controller = null;
    _misuse = null;
    if (controller == null) return;
    controller.removeListener(_changed);
    _viewController?.detach(controller);
    _viewController = null;
    controller.dispose();
  }

  void _wake({required ImageDownloadController controller, required bool isStartedAutomatically}) {
    if (isStartedAutomatically) {
      controller.start();
    } else {
      controller.lookUp().ignore();
    }
  }

  void _changed() {
    final shown = state.runtimeType;
    if (shown == _shown && (shown == ImageDownloadRunning || shown == ImageDownloadPaused)) {
      return;
    }
    _shown = shown;
    onChanged();
  }
}
