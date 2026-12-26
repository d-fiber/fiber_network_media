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

import 'package:fiber_app_network_media/src/cache/reference_counts.dart';
import 'package:fiber_app_network_media/src/download/partial_download.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:meta/meta.dart';

/// The partial downloads kept for a resume, and the paused callers that
/// claim them.
///
/// The bytes of a download that stops are worth keeping only when a caller
/// paused, and so will resume: a download left by callers that cancelled,
/// or by widgets that left the screen, deletes its partial file. A claim
/// is that promise to resume; the bytes are kept while one claim is left,
/// or while a download that resumes them runs, and dropped as soon as the
/// last claim is released otherwise, even when the download that kept them
/// has not finished stopping yet.
///
/// A partial file being deleted is never given to the next download of its
/// image: [take] waits for the deletion, so a download started right after
/// a cancel or a restart begins from the first byte, on a file of its own.
@internal
final class PartialDownloads {
  final ImageStorage _storage;
  final Map<MediaKey, PartialDownload> _kept = {};
  final Map<MediaKey, Future<void>> _deleting = {};
  final ReferenceCounts<MediaKey> _claims = ReferenceCounts<MediaKey>();

  /// The partial downloads whose files are in [_storage].
  PartialDownloads(this._storage);

  /// Whether a partial download of [key] is kept.
  bool holds(MediaKey key) => _kept.containsKey(key);

  /// Claims the bytes of [key] for a resume.
  void claim(MediaKey key) => _claims.add(key);

  /// Gives back a claim of [claim] on [key]: once none is left, the
  /// partial download and its file are deleted, unless [isTakenOver] says
  /// that a download of [key] that goes on resumes them.
  Future<void> release({required MediaKey key, required bool isTakenOver}) async {
    _claims.remove(key);
    if (!_claims.contains(key) && !isTakenOver) {
      await delete(key);
    }
  }

  /// Keeps [partial] for a resume when a paused caller claims it, and
  /// deletes its file otherwise.
  Future<void> keepOrDelete({required MediaKey key, required PartialDownload partial}) async {
    if (_claims.contains(key)) {
      _kept[key] = partial;
      return;
    }
    await _deletePart(key: key, partial: partial);
  }

  /// The partial download of [key] to resume, when its file still holds
  /// the bytes counted; a file gone or of another size is deleted, and the
  /// download starts over.
  ///
  /// It first waits for a deletion of the partial file of [key] that runs.
  Future<PartialDownload?> take(MediaKey key) async {
    for (var deleting = _deleting[key]; deleting != null; deleting = _deleting[key]) {
      await deleting;
    }
    final partial = _kept.remove(key);
    if (partial == null) return null;
    if (await _storage.partSizeOf(partial.fileName) == partial.receivedBytes) return partial;
    await _deletePart(key: key, partial: partial);
    return null;
  }

  /// Deletes the partial download of [key] and its file, when one is kept.
  Future<void> delete(MediaKey key) async {
    if (_kept.remove(key) case final partial?) {
      await _deletePart(key: key, partial: partial);
    }
  }

  /// Every partial download kept: `all.forget()` forgets them, and the
  /// caller deletes their files.
  PartialDownloadSelection get all => PartialDownloadSelection(_kept);

  Future<void> _deletePart({required MediaKey key, required PartialDownload partial}) {
    final deleting = _storage.part(partial.fileName).delete();
    _deleting[key] = deleting;
    return deleting.whenComplete(() {
      if (identical(_deleting[key], deleting)) {
        _deleting.remove(key);
      }
    });
  }
}

/// The partial downloads kept, chosen by `PartialDownloads.all`.
@internal
final class PartialDownloadSelection {
  final Map<MediaKey, PartialDownload> _kept;

  /// The selection of the partial downloads of [_kept].
  const PartialDownloadSelection(this._kept);

  /// Forgets the selected partial downloads, whose files the caller
  /// deletes.
  void forget() => _kept.clear();
}
