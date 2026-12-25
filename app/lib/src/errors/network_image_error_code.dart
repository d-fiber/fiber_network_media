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

/// What went wrong in a `NetworkImageException`, for a screen that reacts
/// to each case:
///
/// ```dart
/// switch (failure.code) {
///   case NetworkImageErrorCode.network || NetworkImageErrorCode.timeout:
///     showRetry();
///   case NetworkImageErrorCode.cancelled:
///     break;
///   case _:
///     showBrokenImage();
/// }
/// ```
enum NetworkImageErrorCode {
  /// The cache was used before `NetworkImageCache.initialize()`, or after
  /// `NetworkImageCache.dispose()`.
  notInitialized,

  /// `NetworkImageCache.configure()` was called while the cache runs,
  /// between `NetworkImageCache.initialize()` and
  /// `NetworkImageCache.dispose()`: call it before, in `main`.
  alreadyInitialized,

  /// The options given to `NetworkImageCache.configure()`, or the time to
  /// live given to one request, cannot be used: a time to live, a timeout
  /// or a size of zero or less, or no download allowed at once. Also the
  /// code of a widget given a `NetworkImageViewController` that already
  /// drives another widget.
  invalidOptions,

  /// The URL is not an `http` or `https` URL.
  invalidUrl,

  /// The server answered with a status other than 200, 304 to a
  /// revalidation, or 206 to a resumed download:
  /// `NetworkImageException.statusCode` holds it, and
  /// `NetworkImageException.retryAfter` the wait a 429 or a 503 asked.
  httpStatus,

  /// The server answered with part of the image (206) to a request that
  /// asked for all of it, or ended its body quietly before the bytes it
  /// announced. On a device, a body cut short is seen as a closed
  /// connection first, so that case gives [network].
  incompleteResponse,

  /// The server sent no byte for longer than the timeout of the options,
  /// or the download took longer than their total timeout.
  timeout,

  /// The image is larger than the most bytes of the options: the server
  /// announced more, or sent more.
  tooLarge,

  /// The connection failed: no network, a name that does not resolve, a
  /// refused connection, a broken TLS handshake, too many redirects, or a
  /// server that closed it before the end of the body.
  network,

  /// The bytes are not an image the engine of Flutter can decode.
  undecodable,

  /// A blurhash to draw is not one: its length does not match the count of
  /// components it announces, a character is not a digit of base 83, or a
  /// component is out of its range.
  invalidBlurHash,

  /// The file could not be written or read in the cache folder: a full
  /// disk, a folder the app cannot write, or no cache folder on this
  /// system.
  storage,

  /// The caller gave up waiting, through its `ImageCancellation`.
  cancelled,
}
