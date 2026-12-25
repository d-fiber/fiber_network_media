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
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_network_media/files.dart';
import 'package:fiber_network_media_example/src/video.dart';

final class VideoShelf {
  final int maxBytes;

  final Duration keepFor;

  final MediaEntries _entries;
  final MediaFiles _files;
  late final MediaEviction _eviction = MediaEviction(
    entries: _entries,
    files: _files,
    kind: MediaKind.video,
    isInUse: (key) => key == _playing,
  );
  late final StreamSubscription<MediaRemoval> _removals;
  MediaKey? _playing;

  VideoShelf({
    required this._entries,
    required this._files,
    required this.maxBytes,
    this.keepFor = const Duration(days: 30),
  }) {
    _removals = NetworkMediaChanges.removals.listen(_forget);
  }

  static Future<VideoShelf> open({required int maxBytes}) async {
    final shelf = VideoShelf(
      entries: await MediaEntries.open(),
      files: MediaFiles.ofKind(MediaKind.video),
      maxBytes: maxBytes,
    );
    await shelf.prepare();
    return shelf;
  }

  Uri? get playing {
    final key = _playing;
    return key == null ? null : _entries.find(key)?.uri;
  }

  Future<void> prepare() async {
    await _files.prepare();
    await _eviction.purgeExpired();
    await _eviction.sweepOrphans();
  }

  Future<MediaEntry> save({required Video video, required String mimeType, required Stream<List<int>> bytes}) async {
    final key = MediaKey.of(video.url);
    final kind = MediaKind.of(mimeType: mimeType, url: video.url);
    final fileName = MediaFileName.of(key: key, url: video.url, mimeType: mimeType, kind: kind);
    final byteSize = await _files.write(fileName: fileName, bytes: bytes);
    final now = clock.now();
    final entry = MediaEntry(
      id: key,
      url: video.url.toString(),
      kind: kind,
      mimeType: mimeType,
      byteSize: byteSize,
      fileName: fileName,
      width: video.width,
      height: video.height,
      duration: video.duration,
      extras: MediaExtras([MediaExtra(name: 'title', value: video.title)]),
      createdAt: now,
      lastUsedAt: now,
      expiresAt: now.add(keepFor),
    );
    _entries.save(entry);
    await _eviction.keepUnder(maxBytes: maxBytes, spared: key);
    return entry;
  }

  String? play(Uri url) {
    final entry = _entries.findByUrl(url);
    final now = clock.now();
    if (entry == null || entry.isExpiredAt(now)) return null;
    _entries.markUsed(keys: [entry.id], at: now);
    _playing = entry.id;
    return _files.pathOf(entry.fileName);
  }

  void stop() => _playing = null;

  List<MediaEntry> saved() => _entries
      .leastRecentlyUsed(
        limit: _entries.count(kind: MediaKind.video),
        kind: MediaKind.video,
      )
      .reversed
      .toList();

  int get totalBytes => _entries.totalBytes(kind: MediaKind.video);

  Future<void> close() async {
    _eviction.stop();
    await _removals.cancel();
    _entries.close();
  }

  void _forget(MediaRemoval removal) {
    final playing = _playing;
    if (playing == null) return;
    final removed = removal.urlsOf(MediaKind.video).map(MediaKey.of);
    if (removed.contains(playing)) {
      _playing = null;
    }
  }
}
