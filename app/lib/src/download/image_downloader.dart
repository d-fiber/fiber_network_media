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

import 'package:clock/clock.dart';
import 'package:fiber_app_network_media/src/cache/image_request.dart';
import 'package:fiber_app_network_media/src/cache/ready_cache.dart';
import 'package:fiber_app_network_media/src/download/download_slots.dart';
import 'package:fiber_app_network_media/src/download/image_download.dart';
import 'package:fiber_app_network_media/src/download/image_http_client.dart';
import 'package:fiber_app_network_media/src/download/image_version.dart';
import 'package:fiber_app_network_media/src/download/partial_download.dart';
import 'package:fiber_app_network_media/src/download/partial_downloads.dart';
import 'package:fiber_app_network_media/src/download/server_answer.dart';
import 'package:fiber_app_network_media/src/download/server_query.dart';
import 'package:fiber_app_network_media/src/errors/network_image_error_code.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_app_network_media/src/image/cached_image.dart';
import 'package:fiber_app_network_media/src/image/image_facts.dart';
import 'package:fiber_app_network_media/src/image/image_inspector.dart';
import 'package:fiber_app_network_media/src/storage/image_entry_extension.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_app_network_media/src/storage/stored_image.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:meta/meta.dart';

/// Turns a request the cache cannot serve from the device into a kept
/// image: a download slot, the answer of the server, the file, its facts,
/// and its entry.
///
/// An image the server says did not change keeps its file for another time
/// to live. An image that comes is streamed to its file, after the bytes
/// of a paused download when the server sends the rest, then inspected for
/// its size and its blurhash. A download that stops keeps its bytes for a
/// resume when a paused caller claims them and the server can send the
/// rest, and deletes them otherwise.
@internal
final class ImageDownloader {
  /// Sends the queries to the server.
  final ImageHttpClient client;

  /// Where the images are kept.
  final ImageStorage storage;

  /// How many downloads run at once.
  final DownloadSlots slots;

  /// The partial downloads kept for a resume.
  final PartialDownloads partials;

  /// Learns the size and the blurhash of an image.
  final ImageInspector inspector;

  /// The downloader of [client], keeping the images in [storage], at most
  /// as many at once as [slots] allows, resuming from [partials], and
  /// inspecting with [inspector].
  ImageDownloader({
    required this.client,
    required this.storage,
    required this.slots,
    required this.partials,
    required this.inspector,
  });

  /// The image of [download], kept in [cache]; [stale] is the expired entry
  /// whose file is still there, asked again with its version.
  Future<CachedImage> download({
    required ImageDownload download,
    required MediaEntry? stale,
    required ReadyCache cache,
  }) async {
    final request = download.request;
    if (!await slots.take(download.aborted)) {
      throw NetworkImageException.cancelled(request.url);
    }
    final _WrittenImage written;
    try {
      final partial = await partials.take(request.key);
      download.report(partial?.progress ?? ImageDownload.nothingReceived);
      final answer = await _ask(download: download, stale: stale?.version, partial: partial);
      switch (answer) {
        case ImageUnchanged():
          return _renew(request: request, stale: stale, cache: cache);
        case final ImageBody body:
          written = await _write(download: download, body: body, partial: partial);
      }
    } finally {
      slots.release();
    }
    return _record(written: written, stale: stale, cache: cache);
  }

  /// Asks the server for the image: the rest of [partial] when there is
  /// one, else whether the [stale] version changed, else the whole image.
  /// When the server cannot be reached, a [partial] is kept for the next
  /// try, as long as a paused caller claims it.
  Future<ServerAnswer> _ask({
    required ImageDownload download,
    required ImageVersion? stale,
    required PartialDownload? partial,
  }) async {
    try {
      return await client.send(
        query: ServerQuery.of(url: download.url, stale: stale, partial: partial),
        abort: download.aborted,
      );
    } on Object {
      if (partial != null) {
        await partials.keepOrDelete(key: download.request.key, partial: partial);
      }
      rethrow;
    }
  }

  /// Writes [body] after the bytes of [partial] it completes, or from its
  /// start. A write that stops keeps its bytes for a resume when a paused
  /// caller claims them and the server can send the rest, and deletes
  /// them otherwise.
  Future<_WrittenImage> _write({
    required ImageDownload download,
    required ImageBody body,
    required PartialDownload? partial,
  }) async {
    final request = download.request;
    final resumed = body.offset > 0 ? partial : null;
    final fileName =
        resumed?.fileName ??
        MediaFileName.of(key: request.key, url: request.url, mimeType: body.contentType, kind: MediaKind.image);
    if (partial != null && resumed == null && partial.fileName != fileName) {
      await storage.part(partial.fileName).delete();
    }
    final version = resumed?.version ?? body.version;
    try {
      final stored = await storage.write(
        fileName: fileName,
        url: request.url,
        bytes: download.reporting(body),
        offset: body.offset,
      );
      return _WrittenImage(
        request: request,
        body: body,
        fileName: fileName,
        stored: stored,
        version: version,
        resumed: resumed,
      );
    } on Object catch (error) {
      final isWorthKeeping = switch (error) {
        NetworkImageException(code: NetworkImageErrorCode.storage || NetworkImageErrorCode.tooLarge) => false,
        _ => true,
      };
      final received = download.receivedBytes;
      if (!isWorthKeeping || !body.isResumable || received <= 0) {
        await storage.part(fileName).delete();
      } else {
        await partials.keepOrDelete(
          key: request.key,
          partial: PartialDownload(
            fileName: fileName,
            receivedBytes: received,
            totalBytes: body.totalBytes,
            version: version,
            contentType: body.contentType ?? resumed?.contentType,
            blurHash: body.blurHash ?? resumed?.blurHash,
          ),
        );
      }
      rethrow;
    }
  }

  /// Saves the entry of the image [written], replacing [stale], and gives
  /// the image.
  Future<CachedImage> _record({
    required _WrittenImage written,
    required MediaEntry? stale,
    required ReadyCache cache,
  }) async {
    final request = written.request;
    final facts = await _inspect(written);
    final now = clock.now().toUtc();
    final entry = MediaEntry(
      id: request.key,
      url: request.url.toString(),
      mimeType: written.body.contentType ?? written.resumed?.contentType,
      byteSize: written.stored.byteSize,
      fileName: written.fileName,
      width: facts.width,
      height: facts.height,
      blurHash: facts.blurHash?.value,
      etag: written.version.etag,
      lastModified: written.version.lastModified,
      createdAt: now,
      lastUsedAt: now,
      expiresAt: now.add(request.ttl),
    );
    cache.entries.save(entry);
    if (stale != null && stale.fileName != written.fileName) {
      await storage.delete([stale.fileName]);
    }
    unawaited(cache.upkeep.afterDownload(request.key));
    return entry.toImage(written.stored.location);
  }

  /// The facts of the image [written]; an image the engine does not decode
  /// has its file deleted.
  Future<ImageFacts> _inspect(_WrittenImage written) async {
    final request = written.request;
    final serverBlurHash = written.body.blurHash ?? written.resumed?.blurHash;
    try {
      return await inspector.inspect(
        url: request.url,
        location: written.stored.location,
        knownBlurHash: request.validBlurHash ?? _validBlurHash(serverBlurHash),
      );
    } on Object {
      await storage.delete([written.fileName]);
      rethrow;
    }
  }

  /// The image unchanged on the server, kept for another time to live.
  CachedImage _renew({required ImageRequest request, required MediaEntry? stale, required ReadyCache cache}) {
    if (stale == null) {
      throw NetworkImageException.httpStatus(url: request.url, statusCode: 304);
    }
    final now = clock.now().toUtc();
    final entry = stale.copyWith(lastUsedAt: now, expiresAt: now.add(request.ttl));
    cache.entries.save(entry);
    return entry.toImage(storage.locate(fileName: entry.fileName, url: request.url));
  }

  static BlurHash? _validBlurHash(String? text) => switch (text) {
    final text? when BlurHash(text).isValid => BlurHash(text),
    _ => null,
  };
}

/// What a download wrote: the answer of the server, the file, the version
/// of the bytes, and the partial download it completed, if any.
final class _WrittenImage {
  final ImageRequest request;
  final ImageBody body;
  final MediaFileName fileName;
  final StoredImage stored;
  final ImageVersion version;
  final PartialDownload? resumed;

  _WrittenImage({
    required this.request,
    required this.body,
    required this.fileName,
    required this.stored,
    required this.version,
    required this.resumed,
  });
}
