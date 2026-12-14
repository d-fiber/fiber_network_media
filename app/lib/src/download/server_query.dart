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
import 'package:fiber_app_network_media/src/download/partial_download.dart';
import 'package:meta/meta.dart';

/// What the cache asks the server for an image: all of it, whether it
/// changed, or the rest of a paused download.
///
/// Each query says which headers it sends. The answers each one accepts
/// differ too: only a revalidation takes a 304, and only a resume takes a
/// 206, so the client reads the answer with the query in hand.
///
/// ```dart
/// final query = ServerQuery.of(url: url, stale: entry.version, partial: null);
/// // a RevalidationQuery, sending If-None-Match and If-Modified-Since
/// ```
@internal
sealed class ServerQuery {
  /// The URL of the image.
  final Uri url;

  const ServerQuery(this.url);

  /// The query that fits what the cache holds of [url]: the rest of
  /// [partial] when the server can tell its version, else whether the
  /// [stale] version changed, else the whole image.
  factory ServerQuery.of({required Uri url, required ImageVersion? stale, required PartialDownload? partial}) {
    if (partial case final partial? when partial.version.ifRange != null) {
      return ResumeQuery(url: url, partial: partial);
    }
    if (stale != null) return RevalidationQuery(url: url, version: stale);
    return WholeImageQuery(url);
  }

  /// The headers of this query, added to those of the options.
  Map<String, String> get headers;
}

/// A query for the whole image, as for an image never seen.
final class WholeImageQuery extends ServerQuery {
  /// The query for the whole image at [url].
  const WholeImageQuery(super.url);

  @override
  Map<String, String> get headers => const {};
}

/// A query asking whether an expired image changed: the server answers 304
/// when it did not, and the whole image otherwise.
final class RevalidationQuery extends ServerQuery {
  /// The version the cache holds.
  final ImageVersion version;

  /// The query of [url], kept as [version].
  const RevalidationQuery({required Uri url, required this.version}) : super(url);

  @override
  Map<String, String> get headers => version.revalidationHeaders;
}

/// A query for the rest of a paused download: the server answers 206 from
/// the first byte missing, or the whole image when it changed.
final class ResumeQuery extends ServerQuery {
  /// The bytes kept so far.
  final PartialDownload partial;

  /// The query of the rest of [partial], the image at [url].
  const ResumeQuery({required Uri url, required this.partial}) : super(url);

  @override
  Map<String, String> get headers => {'range': 'bytes=${partial.receivedBytes}-', 'if-range': ?partial.version.ifRange};
}
