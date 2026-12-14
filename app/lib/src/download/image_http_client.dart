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
import 'dart:typed_data';

import 'package:fiber_app_network_media/src/cache/network_image_cache_options.dart';
import 'package:fiber_app_network_media/src/download/content_range.dart';
import 'package:fiber_app_network_media/src/download/image_version.dart';
import 'package:fiber_app_network_media/src/download/retry_delay.dart';
import 'package:fiber_app_network_media/src/download/server_answer.dart';
import 'package:fiber_app_network_media/src/download/server_query.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';

/// Sends the queries of the cache and streams the bodies of the answers,
/// chunk after chunk, so that a photo of a hundred megabytes never sits in
/// memory.
///
/// Redirects are followed, up to [maxRedirects]. Every failure is a
/// `NetworkImageException`: a status the query does not accept, a 206 to a
/// query for the whole image, a body shorter than announced, a silence
/// longer than the timeout of the options, a failed connection.
///
/// A [ResumeQuery] the server cannot honor, because its 206 does not start
/// where the partial file ends, carries another `ETag`, or is a 416, is
/// sent again as a [WholeImageQuery]. A server that sends the whole image
/// instead of the rest, because it ignores ranges or the image changed,
/// starts it again from its first byte.
@internal
final class ImageHttpClient {
  /// The most redirects followed before the download fails with the code
  /// `network`.
  static const int maxRedirects = 5;

  /// The client the requests are sent with.
  final http.Client client;

  /// The options of the cache.
  final NetworkImageCacheOptions options;

  /// A client sending with [client], under the timeout, the headers and
  /// the blurhash header of [options].
  ImageHttpClient({required this.client, required this.options});

  /// Sends [query] and gives the answer of the server, stopping as soon as
  /// [abort] completes, with the code `cancelled`.
  Future<ServerAnswer> send({required ServerQuery query, required Future<void> abort}) async {
    final response = await _send(query: query, abort: abort);
    return _answerOf(query: query, response: response) ?? send(query: WholeImageQuery(query.url), abort: abort);
  }

  /// The whole body of [url], for a browser, where an image is read again
  /// from its URL and the HTTP cache of the browser serves it.
  Future<Uint8List> read(Uri url) async {
    final answer = await send(query: WholeImageQuery(url), abort: Completer<void>().future);
    final builder = BytesBuilder(copy: false);
    if (answer case ImageBody(:final bytes)) {
      await bytes.forEach(builder.add);
    }
    return builder.takeBytes();
  }

  Future<http.StreamedResponse> _send({required ServerQuery query, required Future<void> abort}) async {
    final url = query.url;
    final stop = Completer<void>();
    unawaited(abort.then((_) => _complete(stop)));
    final request = http.AbortableRequest('GET', url, abortTrigger: stop.future)
      ..followRedirects = true
      ..maxRedirects = maxRedirects
      ..headers.addAll(options.headers)
      ..headers.addAll(query.headers);
    try {
      return await client.send(request).timeout(options.timeout);
    } on TimeoutException {
      _complete(stop);
      throw NetworkImageException.timeout(url: url, after: options.timeout);
    } on Object catch (error, stackTrace) {
      throw _failure(url: url, error: error, stackTrace: stackTrace);
    }
  }

  /// What [response] means for [query], or `null` when the rest of a
  /// paused download cannot be trusted and the whole image is to be asked
  /// again.
  ServerAnswer? _answerOf({required ServerQuery query, required http.StreamedResponse response}) {
    final url = query.url;
    final status = response.statusCode;
    if (status == 200) return _bodyOf(url: url, response: response, offset: 0);
    if (query case ResumeQuery(:final partial) when status == 206) {
      final range = ContentRange.parse(response.headers['content-range']);
      final sentEtag = response.headers['etag'];
      final keptEtag = partial.version.etag;
      final isTheRest =
          range?.start == partial.receivedBytes && (keptEtag == null || sentEtag == null || keptEtag == sentEtag);
      if (range != null && isTheRest) {
        return _bodyOf(url: url, response: response, offset: range.start);
      }
    }
    _drop(response);
    if (query is ResumeQuery && (status == 206 || status == 416)) return null;
    if (query is RevalidationQuery && status == 304) {
      return const ImageUnchanged();
    }
    if (status == 206) {
      throw NetworkImageException.incompleteResponse(
        url: url,
        problem: 'it answered 206 to a request for the whole image',
      );
    }
    throw NetworkImageException.httpStatus(
      url: url,
      statusCode: status,
      retryAfter: retryDelayOf(response.headers['retry-after']),
    );
  }

  ImageBody _bodyOf({required Uri url, required http.StreamedResponse response, required int offset}) {
    final headers = response.headers;
    final version = ImageVersion(etag: headers['etag'], lastModified: headers['last-modified']);
    final encoding = headers['content-encoding'];
    final isEncoded = encoding != null && encoding.toLowerCase() != 'identity';
    final isRangeAccepted = headers['accept-ranges']?.toLowerCase() == 'bytes' && version.ifRange != null;
    return ImageBody(
      bytes: _streamOf(url: url, response: response),
      offset: offset,
      totalBytes: offset > 0
          ? ContentRange.parse(headers['content-range'])?.total
          : encoding == null
          ? response.contentLength
          : null,
      isResumable: !isEncoded && (offset > 0 || isRangeAccepted),
      contentType: headers['content-type'],
      version: version,
      blurHash: switch (options.blurHashHeader) {
        final name? => headers[name.toLowerCase()],
        null => null,
      },
    );
  }

  Stream<List<int>> _streamOf({required Uri url, required http.StreamedResponse response}) async* {
    var received = 0;
    try {
      await for (final chunk in response.stream.timeout(options.timeout)) {
        received += chunk.length;
        yield chunk;
      }
    } on TimeoutException {
      throw NetworkImageException.timeout(url: url, after: options.timeout);
    } on NetworkImageException {
      rethrow;
    } on Object catch (error, stackTrace) {
      throw _failure(url: url, error: error, stackTrace: stackTrace);
    }
    final announced = response.contentLength;
    if (announced != null && received < announced) {
      throw NetworkImageException.incompleteResponse(
        url: url,
        problem: 'it announced $announced bytes and sent $received',
      );
    }
  }

  static void _drop(http.StreamedResponse response) => unawaited(response.stream.listen(null).cancel());

  static NetworkImageException _failure({required Uri url, required Object error, required StackTrace stackTrace}) =>
      switch (error) {
        http.RequestAbortedException() => NetworkImageException.cancelled(url),
        _ => NetworkImageException.network(url: url, cause: error, causeStackTrace: stackTrace),
      };

  static void _complete(Completer<void> completer) {
    if (!completer.isCompleted) {
      completer.complete();
    }
  }
}
