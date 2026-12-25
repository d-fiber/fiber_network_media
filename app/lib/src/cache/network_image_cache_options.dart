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

import 'package:fiber_app_network_media/src/cache/ttl_limit.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:flutter/foundation.dart';

/// How the cache keeps the images, as `NetworkImageCache.configure` sets
/// them and `NetworkImageCache.instance.options` reads them back.
///
/// Each image is kept for [ttl] after it was downloaded, then asked again
/// to the server, which answers 304 when it did not change, and deleted
/// with its file in the background. When the files hold more than
/// [maxBytes] bytes, the images used least recently are deleted first.
///
/// ```dart
/// NetworkImageCache.configure(
///   ttl: const Duration(days: 7),
///   maxBytes: 200000000,
/// );
/// final ttl = NetworkImageCache.instance.options.ttl;
/// ```
@immutable
final class NetworkImageCacheOptions {
  /// How long an image is kept when [ttl] is left out: 30 days.
  static const Duration defaultTtl = Duration(days: 30);

  /// How many bytes the files may hold when [maxBytes] is left out:
  /// 500000000, that is 500 MB.
  static const int defaultMaxBytes = 500000000;

  /// How many downloads run at once when [maxConcurrentDownloads] is left
  /// out: 6, the connections a browser opens to one server.
  static const int defaultMaxConcurrentDownloads = 6;

  /// How long the server may stay silent when [timeout] is left out: 30
  /// seconds.
  static const Duration defaultTimeout = Duration(seconds: 30);

  /// How long an image is kept after it was downloaded or revalidated, 30
  /// days by default. A request can give its own, such as
  /// `cache.image(url, ttl: const Duration(hours: 1))`.
  final Duration ttl;

  /// The most bytes the files of the cache may hold, 500000000 (500 MB) by
  /// default. Past it, the images used least recently are deleted, after
  /// each download, until the files hold less. An image larger than this is
  /// still given to its caller, then deleted at the next download.
  final int maxBytes;

  /// How many images are downloaded at once, at least 1. The others wait
  /// their turn, in the order they were asked for.
  final int maxConcurrentDownloads;

  /// How long the server may take to answer, then between two chunks of
  /// the image, before the download fails with the code `timeout`.
  final Duration timeout;

  /// The headers sent with every download, such as an `Authorization`
  /// for images behind a login. They are never stored.
  ///
  /// They go to every host the cache downloads from, whatever the URL, so
  /// give a credential here only when every image URL the app shows is on
  /// a host it trusts: an app that shows images its users link would send
  /// it to any host they choose. On a redirect to another origin, the
  /// `dart:io` client drops `Authorization`, but not the other headers.
  final Map<String, String> headers;

  /// The response header that holds the blurhash of the image, read in
  /// place of computing one, `null` to always compute it. A blurhash given
  /// to the request comes first.
  final String? blurHashHeader;

  /// The most bytes one image may have, `null` for no limit. A download
  /// whose server announces more, or sends more, stops there and fails
  /// with the code `tooLarge`, so that a server that never ends its body
  /// cannot fill the disk.
  final int? maxImageBytes;

  /// How long one download may take in all, from its request to its last
  /// byte, before it fails with the code `timeout`, `null` for no limit.
  /// Unlike [timeout], it also stops a server that sends a byte now and
  /// then, never staying silent long enough to time out.
  final Duration? totalTimeout;

  /// The options of an app, each one left out set to its default.
  const NetworkImageCacheOptions({
    this.ttl = defaultTtl,
    this.maxBytes = defaultMaxBytes,
    this.maxConcurrentDownloads = defaultMaxConcurrentDownloads,
    this.timeout = defaultTimeout,
    this.headers = const {},
    this.blurHashHeader,
    this.maxImageBytes,
    this.totalTimeout,
  });

  /// Throws a `NetworkImageException` of code `invalidOptions` unless
  /// every option can be used.
  @internal
  void check() {
    if (ttl <= Duration.zero) {
      throw NetworkImageException.invalidOptions(
        'ttl is $ttl, but an image has to be kept for some time: give it a '
        'positive duration, such as Duration(days: 30).',
      );
    }
    if (outlivesTheLastDate(ttl)) {
      throw NetworkImageException.invalidOptions(
        'ttl is $ttl, so an image would expire after the last date a '
        'DateTime holds: give it a shorter duration, such as Duration(days: 30).',
      );
    }
    if (maxBytes <= 0) {
      throw NetworkImageException.invalidOptions(
        'maxBytes is $maxBytes, but the files need some room: give it a '
        'positive number of bytes, such as 500000000 for 500 MB.',
      );
    }
    if (maxConcurrentDownloads < 1) {
      throw NetworkImageException.invalidOptions(
        'maxConcurrentDownloads is $maxConcurrentDownloads, so nothing '
        'would ever download: give it 1 or more.',
      );
    }
    if (timeout <= Duration.zero) {
      throw NetworkImageException.invalidOptions(
        'timeout is $timeout, so every download would time out: give it a '
        'positive duration, such as Duration(seconds: 30).',
      );
    }
    if (maxImageBytes case final maxImageBytes? when maxImageBytes <= 0) {
      throw NetworkImageException.invalidOptions(
        'maxImageBytes is $maxImageBytes, so no image would fit: give it a '
        'positive number of bytes, such as 50000000 for 50 MB, or null.',
      );
    }
    if (totalTimeout case final totalTimeout? when totalTimeout <= Duration.zero) {
      throw NetworkImageException.invalidOptions(
        'totalTimeout is $totalTimeout, so every download would time out: '
        'give it a positive duration, such as Duration(minutes: 2), or null.',
      );
    }
  }
}
