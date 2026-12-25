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
import 'dart:ui' as ui;

import 'package:fiber_app_network_media/src/cache/cache_environment.dart';
import 'package:fiber_app_network_media/src/cache/cache_opening.dart';
import 'package:fiber_app_network_media/src/cache/cache_upkeep.dart';
import 'package:fiber_app_network_media/src/cache/image_cancellation.dart';
import 'package:fiber_app_network_media/src/cache/image_request.dart';
import 'package:fiber_app_network_media/src/cache/network_image_cache_options.dart';
import 'package:fiber_app_network_media/src/cache/open_cache.dart';
import 'package:fiber_app_network_media/src/cache/reference_counts.dart';
import 'package:fiber_app_network_media/src/download/download_progress.dart';
import 'package:fiber_app_network_media/src/download/download_slots.dart';
import 'package:fiber_app_network_media/src/download/image_download.dart';
import 'package:fiber_app_network_media/src/download/image_downloader.dart';
import 'package:fiber_app_network_media/src/download/image_http_client.dart';
import 'package:fiber_app_network_media/src/download/partial_downloads.dart';
import 'package:fiber_app_network_media/src/download/running_downloads.dart';
import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_app_network_media/src/image/cached_image.dart';
import 'package:fiber_app_network_media/src/image/image_inspector.dart';
import 'package:fiber_app_network_media/src/storage/image_entry_extension.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:fiber_observable/fiber_observable.dart';
import 'package:meta/meta.dart';

/// The images of the app, downloaded once, kept on the device for a time,
/// and given with their blurhash.
///
/// An app shows the same pictures again and again: the avatars of a list,
/// the cover of a product, the photos of a post. Downloading them each time
/// costs data and battery, and leaves a blank square on screen while the
/// bytes come. The cache downloads each URL once, keeps the file in the
/// cache folder of the app, and computes the blurhash of each image, so
/// that the next screen draws a soft placeholder in its first frame and
/// the image right after.
///
/// What it learned about each image lives in a table of the encrypted
/// database of `database`; the files themselves are not encrypted. An
/// image is kept for the time to live of the options, 30 days by default,
/// then deleted in the background. The downloads stream to the disk, run a
/// few at a time, and one URL asked by ten widgets downloads once.
///
/// The app starts it in `main`, with the options of [configure] when
/// `main` calls it first:
///
/// ```dart
/// NetworkImageCache.configure(ttl: const Duration(days: 7));
/// NetworkImageCache.initialize();
/// final image = await NetworkImageCache.instance.image(url: url);
/// ```
///
/// The widget `NetworkImageView` and the image provider
/// `CachedImageProvider` read it for you.
final class NetworkImageCache {
  static NetworkImageCache? _started;
  static NetworkImageCacheOptions _configured = const NetworkImageCacheOptions();
  static final ObservableBoolean _isInitialized = ObservableBoolean();

  /// The options the cache was started with.
  final NetworkImageCacheOptions options;
  final CacheEnvironment _environment;
  late final ImageStorage _storage;
  late final PartialDownloads _partials;
  late final ImageDownloader _downloader;
  late final CacheOpening _opening;
  final RunningDownloads _downloads = RunningDownloads();
  final ReferenceCounts<MediaKey> _holds = ReferenceCounts<MediaKey>();
  StreamSubscription<MediaRemoval>? _removals;

  /// Whether the cache is started: `true` once [initialize] ran, `false`
  /// again from [dispose].
  ///
  /// A widget that may be built before the startup of the app reads it
  /// rather than catching the error of [instance]:
  ///
  /// ```dart
  /// if (NetworkImageCache.isInitialized.value) {
  ///   NetworkImageCache.instance.progressOf(url).listen(show);
  /// }
  /// ```
  static final Observable<bool> isInitialized = _isInitialized.observable();

  NetworkImageCache._({required this.options, required CacheEnvironment environment}) : _environment = environment {
    final client = ImageHttpClient(client: environment.client, options: options);
    _storage = environment.storage(client);
    _partials = PartialDownloads(_storage);
    _downloader = ImageDownloader(
      client: client,
      storage: _storage,
      slots: DownloadSlots(options.maxConcurrentDownloads),
      partials: _partials,
      inspector: ImageInspector(storage: _storage, encode: environment.encode),
    );
    _opening = CacheOpening(_open);
  }

  /// The cache started by [initialize].
  ///
  /// Throws a `NetworkImageException` of code `notInitialized` before
  /// [initialize], or after [dispose].
  static NetworkImageCache get instance => _instance ?? (throw const NetworkImageException.notInitialized());

  static NetworkImageCache? get _instance => _started;

  static set _instance(NetworkImageCache? cache) {
    _started = cache;
    _isInitialized.value = cache != null;
  }

  /// Sets how the cache keeps the images, before it starts.
  ///
  /// Call it in `main`, before [initialize]. Each value left out takes its default:
  /// see [NetworkImageCacheOptions] for what each one does.
  ///
  /// ```dart
  /// void main() {
  ///   NetworkImageCache.configure(
  ///     ttl: const Duration(days: 7),
  ///     maxBytes: 200000000,
  ///   );
  ///   NetworkImageCache.initialize();
  ///   runApp(const ShopApp());
  /// }
  /// ```
  ///
  /// The options apply to every later start, until the next call. The
  /// `headers` go to every image host: see [NetworkImageCacheOptions.headers]
  /// before giving them a credential.
  ///
  /// Throws a `NetworkImageException` of code `alreadyInitialized` while
  /// the cache runs, between [initialize] and [dispose]: options given
  /// then would be silently ignored, so the mistake shows at once. Throws
  /// one of code `invalidOptions` when a value cannot be used, and keeps
  /// the options as they were.
  static void configure({
    Duration ttl = NetworkImageCacheOptions.defaultTtl,
    int maxBytes = NetworkImageCacheOptions.defaultMaxBytes,
    int maxConcurrentDownloads = NetworkImageCacheOptions.defaultMaxConcurrentDownloads,
    Duration timeout = NetworkImageCacheOptions.defaultTimeout,
    Map<String, String> headers = const {},
    String? blurHashHeader,
    int? maxImageBytes,
    Duration? totalTimeout,
  }) {
    if (_instance != null) {
      throw const NetworkImageException.alreadyInitialized();
    }
    final options = NetworkImageCacheOptions(
      ttl: ttl,
      maxBytes: maxBytes,
      maxConcurrentDownloads: maxConcurrentDownloads,
      timeout: timeout,
      headers: Map.unmodifiable(headers),
      blurHashHeader: blurHashHeader,
      maxImageBytes: maxImageBytes,
      totalTimeout: totalTimeout,
    )..check();
    _configured = options;
  }

  /// Starts the cache with the options of [configure], or the defaults,
  /// before the first image is asked.
  ///
  /// It opens nothing yet: the table and the folder are opened by the
  /// first image asked, so an app that shows no image pays nothing, and
  /// the expired images are deleted in the background at that time.
  /// Calling it again before [dispose] does nothing.
  static void initialize() {
    if (_instance != null) return;
    startWith(options: _configured, environment: CacheEnvironment.system());
  }

  /// Starts the cache with [options] on [environment], as
  /// `startNetworkImageCacheForTest` does with the doubles of a test.
  @internal
  static void startWith({required NetworkImageCacheOptions options, required CacheEnvironment environment}) {
    options.check();
    _instance = NetworkImageCache._(options: options, environment: environment);
  }

  /// Stops the cache: the downloads that run stop, their callers get the
  /// code `cancelled`, the deletions in the background end after their
  /// batch, and the lease of the database is released.
  ///
  /// Does nothing before [initialize]. [instance] throws after it, until
  /// [initialize] runs again. The options of [configure] stay for the next
  /// start.
  static Future<void> dispose() async {
    final cache = _instance;
    if (cache == null) return;
    _instance = null;
    await cache._close();
  }

  /// The image at [url], from the device when it is kept and fresh, from
  /// the server otherwise.
  ///
  /// A new image is downloaded to a file, decoded once to read its size,
  /// and given a blurhash: [blurHash] when the caller knows it, the one in
  /// the header of the options when the server sends it, or one computed
  /// away from the UI thread. It is kept for [ttl], the time to live of
  /// the options by default. When it expired, the server is asked whether
  /// it changed, and a 304 keeps the file for another [ttl].
  ///
  /// The same URL asked while it downloads waits for the same download.
  /// [cancellation] lets this caller give up: it then gets the code
  /// `cancelled`, and the download stops once no caller waits for it.
  ///
  /// Throws a `NetworkImageException`, whose code tells why.
  ///
  /// ```dart
  /// final image = await NetworkImageCache.instance.image(
  ///   url: Uri.parse('https://example.com/cover.jpg'),
  ///   ttl: const Duration(days: 1),
  /// );
  /// ```
  Future<CachedImage> image({required Uri url, Duration? ttl, BlurHash? blurHash, ImageCancellation? cancellation}) =>
      _imageOf(
        request: ImageRequest(url: url, ttl: ttl ?? options.ttl, blurHash: blurHash),
        cancellation: cancellation,
      );

  /// The image of [url] as stored, at once, without checking its file,
  /// `null` when none is stored, it expired, or the table is not open yet.
  ///
  /// A widget reads it in its first frame to draw the blurhash of an image
  /// seen before while [image] checks the file. The first call
  /// opens the table in the background when it is not open yet.
  CachedImage? peek(Uri url) {
    final open = _opening.opened;
    if (open == null) {
      unawaited(_opening.ready().then<void>((_) {}, onError: (Object _) {}));
      return null;
    }
    final entry = open.find(MediaKey.of(url));
    if (entry == null || open.isExpired(entry)) return null;
    return entry.toImage(open.locationOf(entry));
  }

  /// The progress of the download of [url] that runs now, after each
  /// chunk, and an empty stream when none runs.
  ///
  /// It only tells what happens from now on. A screen that needs the
  /// state of the download now, before the next chunk, follows a
  /// `ImageDownloadController` of [url], whose `value` and `stream` give
  /// it, progress included.
  Stream<DownloadProgress> progressOf(Uri url) =>
      _downloads.of(MediaKey.of(url))?.progress ?? const Stream<DownloadProgress>.empty();

  /// Deletes the image of [url] and its files, the partial file of a
  /// paused download included, so that the next request downloads it
  /// again. A download of it that runs goes on; one that a pause just
  /// stopped is let finish first, so that the bytes it keeps go too.
  Future<void> remove(Uri url) async {
    final open = await _opening.ready();
    final key = MediaKey.of(url);
    if (_downloads.of(key) case final stopping? when stopping.isAborted) {
      await stopping.settled;
    }
    await _partials.delete(key);
    if (open.find(key) case final entry?) {
      await open.remove(entry);
    }
  }

  /// Deletes every image and every file of the cache, the partial files
  /// of the paused downloads included, but the downloads that run and the
  /// images they saved while the files were listed. The videos, sounds and
  /// other media that other packages keep on the device stay.
  Future<void> clear() async {
    final open = await _opening.ready();
    open.entries.clear(kind: MediaKind.image);
    _partials.forgetAll();
    final names = await _storage.fileNames();
    final saved = {...open.entries.fileNames()};
    await _storage.delete([
      for (final name in names)
        if (!_downloads.writes(name) && !saved.contains(name)) name,
    ]);
  }

  /// Waits for the image of [request], as [image] does, calling
  /// [onJoined] with the download it waits for, when one runs, so that a
  /// `ImageDownloadController` follows its progress.
  @internal
  Future<CachedImage> follow({
    required ImageRequest request,
    required ImageCancellation cancellation,
    required DownloadJoined onJoined,
  }) => _imageOf(request: request, cancellation: cancellation, onJoined: onJoined);

  /// The image of [url] when it is kept on the device and fresh, its file
  /// checked, `null` otherwise, without a request to the server.
  @internal
  Future<CachedImage?> lookUp(Uri url) async {
    final open = await _opening.ready();
    final entry = open.find(MediaKey.of(url));
    if (entry == null || open.isExpired(entry)) return null;
    final location = await open.checkedLocationOf(entry);
    return location == null ? null : entry.toImage(location);
  }

  /// Asks to keep the bytes of the download of [url] when it stops for
  /// want of a caller, as a paused controller does, until
  /// [releasePartial].
  @internal
  void claimPartial(Uri url) => _partials.claim(MediaKey.of(url));

  /// Gives back a claim of [claimPartial]: once none is left, the bytes
  /// kept for a resume of [url] are deleted, and the next download of it
  /// starts from the first byte, unless a download of [url] that goes on
  /// resumes them.
  @internal
  Future<void> releasePartial(Uri url) {
    final key = MediaKey.of(url);
    // A download that is stopping, as after a pause, resumes nothing: the
    // bytes it kept go, so that a restart never reuses them.
    final running = _downloads.of(key);
    return _partials.release(key: key, isTakenOver: running != null && !running.isAborted);
  }

  /// Calls [onRemoval] with each removal the services announce, from the
  /// first call until the cache is disposed.
  @internal
  void followRemovals(void Function(MediaRemoval removal) onRemoval) => _removals ??= mediaRemovals.listen(onRemoval);

  /// Keeps the image of [url] from the purge and from the budget, while a
  /// controller gives it to a widget, until [releaseHold].
  @internal
  void hold(Uri url) => _holds.add(MediaKey.of(url));

  /// Gives back a hold of [hold].
  @internal
  void releaseHold(Uri url) => _holds.remove(MediaKey.of(url));

  /// The bytes of the image at [url], for `CachedImageProvider`: the
  /// image is asked first, then its file is read, without copying it into
  /// the memory of Dart.
  @internal
  Future<ui.ImmutableBuffer> imageBytes(Uri url) async {
    final cached = await image(url: url);
    return _storage.read(cached.location);
  }

  /// The image of [request], from its file or from a download, which
  /// [onJoined] is told about.
  Future<CachedImage> _imageOf({
    required ImageRequest request,
    required ImageCancellation? cancellation,
    DownloadJoined? onJoined,
  }) async {
    request.check();
    final open = await _opening.ready();
    final running = await _downloads.joinable(request: request, cancellation: cancellation);
    if (running != null) {
      onJoined?.call(running);
      return running.wait(cancellation);
    }
    final entry = open.find(request.key);
    final location = entry == null ? null : await open.checkedLocationOf(entry);
    if (_downloads.isRunning(request.key)) {
      return _imageOf(request: request, cancellation: cancellation, onJoined: onJoined);
    }
    if (entry != null && location != null && !open.isExpired(entry)) {
      open.markUsed(request.key);
      return entry.toImage(location);
    }
    if (cancellation != null && cancellation.isCancelled) {
      throw NetworkImageException.cancelled(request.url);
    }
    final download = _downloads.start(
      request: request,
      work: (download) async => _downloader.download(
        download: download,
        stale: location == null ? null : entry,
        open: await _opening.ready(),
      ),
    );
    onJoined?.call(download);
    return download.wait(cancellation);
  }

  Future<OpenCache> _open() async {
    await _storage.prepare();
    final entries = await _environment.openEntries();
    final open = OpenCache(
      entries: entries,
      storage: _storage,
      upkeep: CacheUpkeep(
        eviction: MediaEviction(entries: entries, files: _storage, kind: MediaKind.image, isInUse: _isInUse),
        maxBytes: options.maxBytes,
      ),
    );
    unawaited(open.upkeep.runAll());
    return open;
  }

  Future<void> _close() async {
    _opening.refuse();
    await _removals?.cancel();
    _removals = null;
    await _downloads.stopAll();
    await _opening.close();
    if (_environment.isOwningClient) {
      _environment.client.close();
    }
  }

  /// Whether the image [key] is in use, so that the upkeep leaves it.
  bool _isInUse(MediaKey key) => _downloads.isRunning(key) || _partials.holds(key) || _holds.contains(key);
}
