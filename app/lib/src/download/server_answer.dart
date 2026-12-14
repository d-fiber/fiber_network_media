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

import 'package:fiber_app_network_media/src/download/image_version.dart';
import 'package:meta/meta.dart';

/// What the server answered to a `ServerQuery`.
@internal
sealed class ServerAnswer {
  const ServerAnswer();
}

/// The server answered 304: the version the cache holds is still current.
final class ImageUnchanged extends ServerAnswer {
  /// The answer that the stored version is current.
  const ImageUnchanged();
}

/// The server answered 200 and is sending the image, or 206 and is
/// sending the rest of a paused download.
final class ImageBody extends ServerAnswer {
  /// The body, chunk after chunk, as it arrives. It fails with a
  /// `NetworkImageException` when the server stops sending for longer
  /// than the timeout, or closes before the bytes it announced.
  final Stream<List<int>> bytes;

  /// How many bytes of the image come before [bytes]: those of the
  /// partial file the server agreed to complete, 0 when it sends the
  /// whole image.
  final int offset;

  /// The size of the whole image, in bytes, [offset] included, `null`
  /// when the server did not say.
  final int? totalBytes;

  /// Whether the server can send the rest of this version later, so that
  /// a pause may keep the bytes received: it accepts ranges of bytes,
  /// gave a version `If-Range` can send, and encodes nothing.
  final bool isResumable;

  /// The `Content-Type` the server sent, `null` when it sent none.
  final String? contentType;

  /// The version the server gave this image.
  final ImageVersion version;

  /// The blurhash the server sent in the header of the options, `null`
  /// when it sent none.
  final String? blurHash;

  /// The image coming as [bytes], after the [offset] bytes already kept.
  const ImageBody({
    required this.bytes,
    required this.offset,
    required this.totalBytes,
    required this.isResumable,
    required this.contentType,
    required this.version,
    required this.blurHash,
  });
}
