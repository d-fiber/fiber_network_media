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
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// An image served the way a test chooses: with or without ranges, chunk
/// after chunk at the pace of [chunkDelay], under a version a test can
/// change between two requests.
final class RangedImage {
  /// The bytes of the whole image.
  Uint8List bytes;

  /// The `ETag` sent, `null` to send none.
  String? etag;

  /// The `Last-Modified` sent, `null` to send none.
  String? lastModified;

  /// The `Content-Type` sent.
  String contentType = 'image/png';

  /// Whether `Accept-Ranges: bytes` is sent.
  bool isRangeAccepted = true;

  /// Whether a `Range` is answered with a 206; when `false`, every request
  /// gets the whole image with a 200.
  bool isHonoringRange = true;

  /// Whether `If-Range` is checked against [etag] and [lastModified]; when
  /// `false`, a range is sent whatever the version asked.
  bool isCheckingIfRange = true;

  /// The bytes of each chunk.
  int chunkSize = 16 * 1024;

  /// The wait before each chunk.
  Duration chunkDelay = Duration.zero;

  /// The wait before the headers.
  Duration headerDelay = Duration.zero;

  /// The `Range` of each request, `null` for none, the first first.
  final List<String?> ranges = [];

  /// The `If-Range` of each request, `null` for none, the first first.
  final List<String?> ifRanges = [];

  /// The status of each answer, the first first.
  final List<int> statuses = [];

  /// The bytes of the body of every answer, added up.
  int bytesSent = 0;

  /// The image of [bytes], under [etag].
  RangedImage({required this.bytes, this.etag = '"v1"'});

  /// Answers [request].
  Future<void> answer(HttpRequest request) async {
    final range = request.headers.value('range');
    final ifRange = request.headers.value('if-range');
    ranges.add(range);
    ifRanges.add(ifRange);
    await Future<void>.delayed(headerDelay);
    final response = request.response;
    if (etag case final etag?) {
      response.headers.set('etag', etag);
    }
    if (lastModified case final lastModified?) {
      response.headers.set('last-modified', lastModified);
    }
    if (isRangeAccepted) {
      response.headers.set('accept-ranges', 'bytes');
    }
    response.headers.contentType = ContentType.parse(contentType);
    final start = _startOf(range: range, ifRange: ifRange);
    if (start != null && start >= bytes.length) {
      statuses.add(416);
      response
        ..statusCode = 416
        ..headers.set('content-range', 'bytes */${bytes.length}');
      await response.close();
      return;
    }
    final from = start ?? 0;
    if (start != null) {
      response
        ..statusCode = 206
        ..headers.set('content-range', 'bytes $from-${bytes.length - 1}/${bytes.length}');
    }
    statuses.add(response.statusCode);
    response.contentLength = bytes.length - from;
    var isClosed = false;
    response.done.then<void>((_) => isClosed = true, onError: (Object _) => isClosed = true).ignore();
    for (var at = from; at < bytes.length && !isClosed; at += chunkSize) {
      await Future<void>.delayed(chunkDelay);
      final end = at + chunkSize > bytes.length ? bytes.length : at + chunkSize;
      response.add(bytes.sublist(at, end));
      bytesSent += end - at;
      await response.flush();
    }
    await response.close();
  }

  int? _startOf({required String? range, required String? ifRange}) {
    if (range == null || !isHonoringRange) return null;
    if (isCheckingIfRange && ifRange != null && ifRange != etag && ifRange != lastModified) {
      return null;
    }
    final match = RegExp(r'^bytes=(\d+)-$').firstMatch(range);
    return int.tryParse(match?.group(1) ?? '');
  }
}

/// A PNG of 1 by 1 pixel, the start of every pattern, so that the bytes of
/// a pattern decode as an image.
final Uint8List _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmM'
  'IQAAAABJRU5ErkJggg==',
);

/// An image of [length] bytes, at least 70: a PNG of one pixel, then bytes
/// that differ from one position to the next, which the decoder skips, so
/// that a resumed download written at the wrong place does not match.
Uint8List patternOf(int length) => shiftedPatternOf(length: length, seed: 0);

/// The image of [patternOf] whose bytes after the PNG are shifted by
/// [seed], for an image that changed.
Uint8List shiftedPatternOf({required int length, required int seed}) =>
    Uint8List.fromList([..._onePixelPng, for (var i = _onePixelPng.length; i < length; i++) (i * 31 + seed) % 251]);
