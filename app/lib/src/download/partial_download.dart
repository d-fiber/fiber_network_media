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

import 'package:fiber_app_network_media/src/download/download_progress.dart';
import 'package:fiber_app_network_media/src/download/image_version.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:flutter/foundation.dart';

/// The first bytes of a paused download, kept in the partial file of
/// [fileName] so that the download goes on from there instead of from the
/// start.
///
/// A partial download is kept only when the server said it can send the
/// rest: it answered with `Accept-Ranges: bytes`, a strong `ETag` or a
/// `Last-Modified`, and no `Content-Encoding`. The download then goes on
/// with `Range: bytes=<receivedBytes>-` and `If-Range`, and the server
/// sends the whole image again when it changed meanwhile.
///
/// It lives as long as the cache does: the next launch deletes the file
/// as one that no entry holds.
@immutable
@internal
final class PartialDownload {
  /// The name the image will have once whole; its bytes so far are in its
  /// partial file.
  final MediaFileName fileName;

  /// How many bytes the partial file holds, at least 1.
  final int receivedBytes;

  /// The size of the whole image, `null` when the server did not say.
  final int? totalBytes;

  /// The version of the image the bytes belong to, sent in `If-Range`.
  final ImageVersion version;

  /// The `Content-Type` of the first answer, `null` when it sent none.
  final String? contentType;

  /// The blurhash the server sent with the first answer, `null` when it
  /// sent none.
  final String? blurHash;

  /// The [receivedBytes] first bytes of the image to be kept as
  /// [fileName].
  const PartialDownload({
    required this.fileName,
    required this.receivedBytes,
    required this.totalBytes,
    required this.version,
    required this.contentType,
    required this.blurHash,
  });

  /// How far the download went before it paused.
  DownloadProgress get progress => DownloadProgress(receivedBytes: receivedBytes, totalBytes: totalBytes);
}
