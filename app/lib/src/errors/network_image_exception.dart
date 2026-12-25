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

import 'package:fiber_app_network_media/src/errors/network_image_error_code.dart';
import 'package:meta/meta.dart';

/// Why the cache could not give an image: the only exception the cache
/// throws.
///
/// [code] tells the case, [message] says what happened and what to do,
/// [url] names the image, and [cause] keeps what failed below the cache,
/// to diagnose it. A failed image is never kept, so the next request for
/// it tries again.
///
/// ```dart
/// try {
///   final image = await NetworkImageCache.instance.image(url: url);
/// } on NetworkImageException catch (failure) {
///   log.images.notLoaded(code: failure.code, error: failure);
/// }
/// ```
final class NetworkImageException implements Exception {
  /// What went wrong.
  final NetworkImageErrorCode code;

  /// What happened, and what to do about it.
  final String message;

  /// The URL of the image, `null` for a mistake in the use of the cache.
  final Uri? url;

  /// The HTTP status the server answered, only for
  /// [NetworkImageErrorCode.httpStatus].
  final int? statusCode;

  /// How long the server asked to wait before the next try, in its
  /// `Retry-After` header, only for [NetworkImageErrorCode.httpStatus], as
  /// a 429 or a 503 sends it, `null` when it did not ask. The cache never
  /// tries again by itself: a screen can wait this long before
  /// `ImageDownloadController.retry`.
  final Duration? retryAfter;

  /// What failed below the cache, `null` when nothing did.
  final Object? cause;

  /// Where [cause] was thrown, `null` without a [cause].
  final StackTrace? causeStackTrace;

  const NetworkImageException._({
    required this.code,
    required this.message,
    this.url,
    this.statusCode,
    this.retryAfter,
    this.cause,
    this.causeStackTrace,
  });

  /// The exception of a use of the cache before
  /// `NetworkImageCache.initialize()` or after `NetworkImageCache.dispose()`.
  @internal
  const NetworkImageException.notInitialized()
    : this._(
        code: NetworkImageErrorCode.notInitialized,
        message:
            'The image cache is not initialized: call '
            'NetworkImageCache.initialize() in main before runApp.',
      );

  /// The exception of a call to `NetworkImageCache.configure()` while the
  /// cache runs.
  @internal
  const NetworkImageException.alreadyInitialized()
    : this._(
        code: NetworkImageErrorCode.alreadyInitialized,
        message:
            'The image cache already runs, so it cannot take new options: '
            'call NetworkImageCache.configure() in main, before '
            'NetworkImageCache.initialize().',
      );

  /// The exception of options that cannot be used, because of [problem].
  @internal
  const NetworkImageException.invalidOptions(String problem)
    : this._(code: NetworkImageErrorCode.invalidOptions, message: problem);

  /// The exception of a [url] that is not an `http` or `https` URL.
  @internal
  NetworkImageException.invalidUrl(Uri url)
    : this._(
        code: NetworkImageErrorCode.invalidUrl,
        message:
            'The image cache only downloads http and https URLs, and $url is '
            'not one.',
        url: url,
      );

  /// The exception of a server that answered [url] with [statusCode],
  /// asking to wait [retryAfter] before the next try when it said so.
  @internal
  NetworkImageException.httpStatus({required Uri url, required int statusCode, Duration? retryAfter})
    : this._(
        code: NetworkImageErrorCode.httpStatus,
        message:
            'The server answered $statusCode to $url'
            '${retryAfter == null ? '' : ', and asked to wait $retryAfter'}.',
        url: url,
        statusCode: statusCode,
        retryAfter: retryAfter,
      );

  /// The exception of a server that sent part of [url] only, as [problem]
  /// says.
  @internal
  NetworkImageException.incompleteResponse({required Uri url, required String problem})
    : this._(
        code: NetworkImageErrorCode.incompleteResponse,
        message: 'The server sent part of $url only: $problem.',
        url: url,
      );

  /// The exception of a server that sent nothing for [after] while
  /// sending [url].
  @internal
  NetworkImageException.timeout({required Uri url, required Duration after})
    : this._(
        code: NetworkImageErrorCode.timeout,
        message: 'The server sent nothing for $after while sending $url.',
        url: url,
      );

  /// The exception of an image at [url] larger than [maxBytes] bytes.
  @internal
  NetworkImageException.tooLarge({required Uri url, required int maxBytes})
    : this._(
        code: NetworkImageErrorCode.tooLarge,
        message: 'The image at $url is larger than the $maxBytes bytes allowed.',
        url: url,
      );

  /// The exception of a connection to [url] that failed with [cause],
  /// thrown at [causeStackTrace].
  @internal
  NetworkImageException.network({required Uri url, required Object cause, required StackTrace causeStackTrace})
    : this._(
        code: NetworkImageErrorCode.network,
        message: 'The connection to $url failed: $cause',
        url: url,
        cause: cause,
        causeStackTrace: causeStackTrace,
      );

  /// The exception of the bytes of [url], which the engine could not
  /// decode, with [cause] thrown at [causeStackTrace].
  @internal
  NetworkImageException.undecodable({required Uri url, required Object cause, required StackTrace causeStackTrace})
    : this._(
        code: NetworkImageErrorCode.undecodable,
        message: 'The bytes of $url are not an image Flutter can decode.',
        url: url,
        cause: cause,
        causeStackTrace: causeStackTrace,
      );

  /// The exception of [hash], drawn as a blurhash but not one.
  @internal
  NetworkImageException.invalidBlurHash(String hash)
    : this._(
        code: NetworkImageErrorCode.invalidBlurHash,
        message:
            '"$hash" is not a blurhash: check its length and its characters, '
            'or leave the blurhash out to compute one.',
      );

  /// The exception of the file of [url], which could not be written or
  /// read because of [cause], thrown at [causeStackTrace].
  @internal
  NetworkImageException.storage({required Uri url, required Object cause, required StackTrace causeStackTrace})
    : this._(
        code: NetworkImageErrorCode.storage,
        message: 'The file of $url could not be kept in the cache folder: $cause',
        url: url,
        cause: cause,
        causeStackTrace: causeStackTrace,
      );

  /// The exception of a system that gave no cache folder, with [cause]
  /// thrown at [causeStackTrace], as in a test without the plugin of
  /// `path_provider`.
  @internal
  const NetworkImageException.noCacheFolder({required Object cause, required StackTrace causeStackTrace})
    : this._(
        code: NetworkImageErrorCode.storage,
        message:
            'The system gave no cache folder to keep the images in. In a test, '
            'start the cache with startNetworkImageCacheForTest, from '
            'package:fiber_app_network_media/testing.dart.',
        cause: cause,
        causeStackTrace: causeStackTrace,
      );

  /// The exception of a widget given a controller that already drives
  /// another widget.
  @internal
  const NetworkImageException.controllerInUse()
    : this._(
        code: NetworkImageErrorCode.invalidOptions,
        message:
            'This NetworkImageViewController already drives another '
            'NetworkImageView: give each widget a controller of its own.',
      );

  /// The exception given to a caller that cancelled its wait for [url].
  @internal
  NetworkImageException.cancelled(Uri url)
    : this._(code: NetworkImageErrorCode.cancelled, message: 'The wait for $url was cancelled.', url: url);

  @override
  String toString() => 'NetworkImageException(${code.name}): $message';
}
