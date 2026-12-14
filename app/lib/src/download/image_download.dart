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

import 'package:fiber_app_network_media/src/cache/image_cancellation.dart';
import 'package:fiber_app_network_media/src/cache/image_request.dart';
import 'package:fiber_app_network_media/src/cache/settled_future.dart';
import 'package:fiber_app_network_media/src/download/download_progress.dart';
import 'package:fiber_app_network_media/src/download/server_answer.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/cached_image.dart';
import 'package:meta/meta.dart';

/// The work of one download, which stops when [ImageDownload.aborted]
/// completes.
typedef DownloadWork = Future<CachedImage> Function(ImageDownload download);

/// Called once a caller waits for an [ImageDownload], so that a controller
/// follows its progress.
typedef DownloadJoined = void Function(ImageDownload download);

/// The one download of an image, started by the request of its first caller
/// and shared by every caller that asks for the same URL while it runs.
///
/// Fifty widgets showing the same avatar make one request, not fifty. Each
/// caller waits with its own `ImageCancellation`: a caller that cancels
/// gets the code `cancelled` at once, and the download stops once the last
/// caller left, so a list scrolled past quickly does not keep downloading
/// what left the screen.
///
/// The outcome reaches each caller through a completer of its own zone,
/// and [settled] completes with no value, so that a caller of another zone,
/// as `NetworkImageCache.dispose` in the tear-down of a widget test, still
/// hears the end of a download that failed.
@internal
final class ImageDownload {
  /// The progress of a download that received nothing yet.
  static const DownloadProgress nothingReceived = DownloadProgress(receivedBytes: 0, totalBytes: null);

  /// The request of the first caller, whose time to live and blurhash the
  /// image gets.
  final ImageRequest request;

  /// Completes once the work ended, whatever it gave.
  late final Future<void> settled;
  final Completer<void> _abort = Completer<void>();
  final StreamController<DownloadProgress> _progress = StreamController<DownloadProgress>.broadcast(sync: true);
  final List<Completer<CachedImage>> _waiters = [];
  DownloadProgress? _latest;

  /// Hands the outcome to a waiter, once the work ended.
  void Function(Completer<CachedImage> waiter)? _outcome;

  /// The download of [request], started at once with [work].
  ImageDownload({required this.request, required DownloadWork work}) {
    final outcome = work(this);
    settled = outcome.settled;
    outcome.then(_deliver, onError: _fail).ignore();
  }

  /// The URL downloaded.
  Uri get url => request.url;

  /// Completes once every caller left, or the cache closed: the download
  /// then stops.
  Future<void> get aborted => _abort.future;

  /// Whether the download was told to stop.
  bool get isAborted => _abort.isCompleted;

  /// The progress of the download, after each chunk.
  Stream<DownloadProgress> get progress => _progress.stream;

  /// The last progress given, `null` while the download waits for a slot.
  DownloadProgress? get latest => _latest;

  /// How many bytes of the image are on the disk, those of a resumed
  /// partial file included.
  int get receivedBytes => _latest?.receivedBytes ?? 0;

  /// Waits for the image, until [cancellation] gives up, if it is given.
  /// A caller that gave up already leaves at once, and stops the download
  /// when nobody else waits for it.
  ///
  /// The future given may be listened to later, as a test does after
  /// `NetworkImageCache.dispose`: its error is then not reported as
  /// uncaught in the meantime.
  Future<CachedImage> wait([ImageCancellation? cancellation]) {
    if (cancellation != null && cancellation.isCancelled) {
      if (_waiters.isEmpty) {
        abort();
      }
      return Future<CachedImage>.error(NetworkImageException.cancelled(url));
    }
    final waiter = Completer<CachedImage>();
    waiter.future.ignore();
    if (_outcome case final outcome?) {
      outcome(waiter);
      return waiter.future;
    }
    _waiters.add(waiter);
    if (cancellation != null) {
      unawaited(cancellation.whenCancelled.then((_) => _leave(waiter)));
    }
    return waiter.future;
  }

  /// Tells the download to stop.
  void abort() {
    if (!_abort.isCompleted) {
      _abort.complete();
    }
  }

  /// Gives [progress] to the callers, as when the download took its slot
  /// and before the first chunk.
  void report(DownloadProgress progress) {
    _latest = progress;
    if (_progress.hasListener) {
      _progress.add(progress);
    }
  }

  /// The bytes of [body], reporting the progress after each chunk, counted
  /// after the bytes it completes.
  Stream<List<int>> reporting(ImageBody body) {
    var received = body.offset;
    final total = body.totalBytes;
    report(DownloadProgress(receivedBytes: received, totalBytes: total));
    return body.bytes.map((chunk) {
      received += chunk.length;
      report(DownloadProgress(receivedBytes: received, totalBytes: total));
      return chunk;
    });
  }

  /// Closes [progress], once the work is over.
  void close() => unawaited(_progress.close());

  void _leave(Completer<CachedImage> waiter) {
    if (!_waiters.remove(waiter)) return;
    waiter.completeError(NetworkImageException.cancelled(url));
    if (_waiters.isEmpty) {
      abort();
    }
  }

  void _deliver(CachedImage image) => _settle((waiter) => waiter.complete(image));

  void _fail(Object error, StackTrace stackTrace) => _settle((waiter) => waiter.completeError(error, stackTrace));

  void _settle(void Function(Completer<CachedImage> waiter) outcome) {
    _outcome = outcome;
    _waiters
      ..forEach(outcome)
      ..clear();
  }
}
