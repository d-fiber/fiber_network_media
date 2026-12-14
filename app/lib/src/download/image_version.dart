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

import 'package:flutter/foundation.dart';

/// The version a server gave an image, from the `ETag` and `Last-Modified`
/// it sent with it.
///
/// The cache sends it back in two cases. When the image expired, it asks
/// whether the image changed (`If-None-Match`, `If-Modified-Since`), and a
/// 304 keeps the file. When a paused download resumes, it asks for the rest
/// of this version only (`If-Range`), and the server sends the whole image
/// when it changed meanwhile.
@immutable
final class ImageVersion {
  /// The `ETag` the server sent, `null` when it sent none.
  final String? etag;

  /// The `Last-Modified` the server sent, `null` when it sent none.
  final String? lastModified;

  /// The version of [etag] and [lastModified], either one `null` when the
  /// server did not send it.
  const ImageVersion({this.etag, this.lastModified});

  /// The headers that ask the server for a version newer than this one.
  Map<String, String> get revalidationHeaders => {
    if (etag case final etag?) 'if-none-match': etag,
    if (lastModified case final lastModified?) 'if-modified-since': lastModified,
  };

  /// The value of the `If-Range` of a request for the rest of this
  /// version: the `ETag` when it is strong, else the `Last-Modified`, and
  /// `null` when neither can tell the version, as RFC 9110 forbids a weak
  /// `ETag` there.
  String? get ifRange => switch (etag) {
    final etag? when !etag.startsWith('W/') => etag,
    _ => lastModified,
  };
}
