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

import 'package:fiber_app_network_media/src/controller/image_download_state.dart';
import 'package:fiber_app_network_media/src/controller/network_image_view_controller.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_app_network_media/src/widgets/cached_image_provider.dart';
import 'package:fiber_app_network_media/src/widgets/image_binding.dart';
import 'package:fiber_app_network_media/src/widgets/image_box.dart';
import 'package:fiber_app_network_media/src/widgets/image_placeholder.dart';
import 'package:fiber_app_network_media/src/widgets/image_view_source.dart';
import 'package:fiber_app_network_media/src/widgets/network_image_error_builder.dart';
import 'package:flutter/widgets.dart';

/// The image at a URL, kept on the device by `NetworkImageCache`, with its
/// blurhash drawn until it arrives, then faded in.
///
/// An image seen before draws its blurhash in the first frame, read from
/// the database, and itself as soon as the engine decoded its file, or at
/// once when the image cache of Flutter still holds it. A new image draws
/// [blurHash] when the app knows it, or [placeholder], or nothing, until
/// it is downloaded.
///
/// The download starts on its own, unless [isStartedAutomatically] is `false`: the
/// widget then never reaches the network by itself. It still draws an
/// image kept on the device and fresh, read from its file, and otherwise
/// its placeholder until [controller] starts the download, as a button
/// does on a metered network.
///
/// When the widget leaves the tree before its image arrived, as in a list
/// scrolled quickly, it stops waiting, and the download stops when no
/// other widget waits for the same URL.
///
/// ```dart
/// NetworkImageView(
///   url: Uri.parse('https://example.com/cover.jpg'),
///   width: 120,
///   height: 80,
///   errorBuilder: (context, error) => const Icon(Icons.broken_image),
/// )
/// ```
final class NetworkImageView extends StatefulWidget implements ImageViewSource {
  /// How long the image takes to fade in when [fadeDuration] is left out.
  static const Duration defaultFadeDuration = Duration(milliseconds: 200);

  /// The URL of the image, `http` or `https`.
  @override
  final Uri url;

  /// The controller that starts, pauses and cancels the download of [url],
  /// and tells its progress, `null` when the widget drives it alone. A
  /// controller drives one widget at a time: a second widget given it
  /// draws an error of code `invalidOptions`.
  @override
  final NetworkImageViewController? controller;

  /// Whether the widget starts the download by itself, `true` by default.
  /// When `false`, it draws an image kept on the device, and its
  /// placeholder otherwise, until [controller] starts.
  @override
  final bool isStartedAutomatically;

  /// The width of the box, in logical pixels, `null` to follow the image.
  final double? width;

  /// The height of the box, in logical pixels, `null` to follow the image.
  final double? height;

  /// How the image and its blurhash fill the box, `BoxFit.cover` by
  /// default.
  final BoxFit fit;

  /// The blurhash the app knows for this image, as an API gives it next to
  /// the URL: drawn at once, and kept in place of computing one.
  @override
  final BlurHash? blurHash;

  /// How long the image is kept, the time to live of the options when
  /// `null`.
  @override
  final Duration? ttl;

  /// What is drawn in place of the blurhash while the image loads.
  final Widget? placeholder;

  /// What is drawn when the image could not be given, its blurhash or
  /// [placeholder] when `null`.
  final NetworkImageErrorBuilder? errorBuilder;

  /// How long the image takes to fade in over its placeholder. An image the
  /// image cache of Flutter still holds is drawn at once.
  final Duration fadeDuration;

  /// The width the image is decoded at, in pixels, to keep less in memory
  /// than the full image, `null` for its own width.
  final int? cacheWidth;

  /// The height the image is decoded at, in pixels, `null` for its own
  /// height.
  final int? cacheHeight;

  /// The description of the image for the screen readers.
  final String? semanticLabel;

  /// The image at [url].
  const NetworkImageView({
    required this.url,
    super.key,
    this.controller,
    this.isStartedAutomatically = true,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.blurHash,
    this.ttl,
    this.placeholder,
    this.errorBuilder,
    this.fadeDuration = defaultFadeDuration,
    this.cacheWidth,
    this.cacheHeight,
    this.semanticLabel,
  });

  @override
  State<NetworkImageView> createState() => _NetworkImageViewState();
}

final class _NetworkImageViewState extends State<NetworkImageView> {
  late final ImageBinding _binding = ImageBinding(_rebuild);
  bool _isFadedIn = false;

  @override
  void initState() {
    super.initState();
    _binding.attach(widget);
  }

  @override
  void didUpdateWidget(NetworkImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _isFadedIn = false;
    }
    _binding.update(old: oldWidget, now: widget);
  }

  @override
  void dispose() {
    _binding.detach();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) {
      setState(() {});
    }
  }

  bool get _isReady =>
      _binding.state is ImageDownloadCompleted || widget.isStartedAutomatically && _binding.peeked != null;

  @override
  Widget build(BuildContext context) {
    final known = _binding.known;
    final placeholder = ImagePlaceholder(
      blurHash: widget.blurHash ?? known?.blurHash,
      fit: widget.fit,
      custom: widget.placeholder,
    );
    final error = _binding.error;
    final Widget content;
    if (error != null) {
      content = widget.errorBuilder?.call(context, error) ?? placeholder;
    } else if (_isReady) {
      content = Stack(
        fit: StackFit.passthrough,
        children: [
          if (!_isFadedIn) Positioned.fill(child: placeholder),
          _FadingImage(
            image: ResizeImage.resizeIfNeeded(
              widget.cacheWidth,
              widget.cacheHeight,
              CachedImageProvider(url: widget.url),
            ),
            widget: widget,
            onShown: () {
              if (mounted && !_isFadedIn) {
                setState(() => _isFadedIn = true);
              }
            },
          ),
        ],
      );
    } else {
      content = placeholder;
    }
    return ImageBox(
      width: widget.width,
      height: widget.height,
      aspectRatio: known?.aspectRatio,
      fallbackAspectRatio: 1,
      child: content,
    );
  }
}

/// The image of a [NetworkImageView], faded in over its placeholder once
/// its first frame is decoded, and drawn at once when the image cache
/// already holds it.
final class _FadingImage extends StatelessWidget {
  final ImageProvider<Object> image;
  final NetworkImageView widget;
  final VoidCallback onShown;

  const _FadingImage({required this.image, required this.widget, required this.onShown});

  @override
  Widget build(BuildContext context) => Image(
    image: image,
    width: widget.width,
    height: widget.height,
    fit: widget.fit,
    semanticLabel: widget.semanticLabel,
    gaplessPlayback: true,
    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
      if (wasSynchronouslyLoaded) return child;
      return AnimatedOpacity(
        opacity: frame == null ? 0 : 1,
        duration: widget.fadeDuration,
        onEnd: frame == null ? null : onShown,
        child: child,
      );
    },
    errorBuilder: (context, error, stackTrace) => switch (error) {
      final NetworkImageException error => widget.errorBuilder?.call(context, error) ?? const SizedBox.shrink(),
      _ => const SizedBox.shrink(),
    },
  );
}
