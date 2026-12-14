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

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_network_media/src/entry/media_extras.dart';
import 'package:fiber_network_media/src/entry/media_file_name.dart';
import 'package:fiber_network_media/src/entry/media_key.dart';
import 'package:fiber_network_media/src/kind/media_kind.dart';

/// What the device keeps about one medium fetched from the network: one
/// row of the table `network_media_cache_entries`.
///
/// An entry says where the bytes are ([fileName], [byteSize]), what they
/// are ([kind], [mimeType] and the facts of the kind), how the server
/// versioned them ([etag], [lastModified]) and how long they stay
/// ([expiresAt], [lastUsedAt]).
///
/// The facts of each kind live in nullable columns, left `null` by the
/// kinds they do not describe:
///
/// | Kind | Facts |
/// | --- | --- |
/// | image | [width], [height], [blurHash] |
/// | video | [width], [height], [duration], [bitRate], [blurHash] of a frame |
/// | audio | [duration], [bitRate], [channelCount], [sampleRate] |
/// | document | [extras], such as a page count |
///
/// Anything else goes in [extras], so that a new fact never needs a
/// migration.
///
/// ```dart
/// final now = DateTime.now().toUtc();
/// final key = MediaKey.of(url);
/// entries.save(MediaEntry(
///   id: key,
///   url: url.toString(),
///   kind: MediaKind.audio,
///   mimeType: 'audio/mpeg',
///   byteSize: 4096,
///   fileName: MediaFileName('${key.value}.mp3'),
///   duration: const Duration(minutes: 3),
///   channelCount: 2,
///   createdAt: now,
///   lastUsedAt: now,
///   expiresAt: now.add(const Duration(days: 30)),
/// ));
/// ```
///
/// The table keeps the name it had when it held images only, so that the
/// images an app already keeps stay known: every row stored before the
/// kinds existed is an image.
@Table(name: 'entries')
final class MediaEntry {
  /// The SHA-256 of [url].
  final MediaKey id;

  /// The URL the medium was asked for, before any redirect.
  final String url;

  /// What the medium is, which tells the facts it fills.
  @Indexed()
  final MediaKind kind;

  /// The `Content-Type` the server sent, such as `video/mp4`, `null` when
  /// it sent none.
  @ColumnName('content_type')
  final String? mimeType;

  /// The size of the file, in bytes, 0 when the bytes are kept elsewhere,
  /// as by a browser.
  final int byteSize;

  /// The name of the file in the folder of its package: [id], then the
  /// extension of the type.
  final MediaFileName fileName;

  /// The width of a picture or of the frames of a video, in pixels, `null`
  /// when it is not known or means nothing for the kind.
  final int? width;

  /// The height of a picture or of the frames of a video, in pixels,
  /// `null` when it is not known or means nothing for the kind.
  final int? height;

  /// The blurhash of a picture or of a frame of a video, drawn while the
  /// bytes load, `null` when there is none.
  final String? blurHash;

  /// How long a video or a sound plays, `null` for the other kinds or
  /// when it is not known.
  final Duration? duration;

  /// The bits per second of a video or a sound, `null` when it is not
  /// known.
  final int? bitRate;

  /// The channels of a sound, 2 for stereo, `null` when it is not known.
  final int? channelCount;

  /// The samples per second of a sound, such as 44100, `null` when it is
  /// not known.
  final int? sampleRate;

  /// The facts no column holds, `null` when there is none.
  @Convert(MediaExtrasConverter())
  final MediaExtras? extras;

  /// The `ETag` the server sent, sent back in `If-None-Match` when the
  /// entry expired, `null` when it sent none.
  final String? etag;

  /// The `Last-Modified` the server sent, sent back in
  /// `If-Modified-Since` when the entry expired, `null` when it sent none.
  final String? lastModified;

  /// When the entry was first written.
  @CreatedAt()
  final DateTime createdAt;

  /// When the medium was last given to a caller, which the eviction under
  /// a budget reads: the least recently used go first.
  @Indexed()
  final DateTime lastUsedAt;

  /// When the medium stops being given without asking the server again,
  /// and may be deleted with its file.
  @Indexed()
  final DateTime expiresAt;

  /// The entry of the medium [id].
  const MediaEntry({
    required this.id,
    required this.url,
    required this.byteSize,
    required this.fileName,
    required this.createdAt,
    required this.lastUsedAt,
    required this.expiresAt,
    this.kind = MediaKind.image,
    this.mimeType,
    this.width,
    this.height,
    this.blurHash,
    this.duration,
    this.bitRate,
    this.channelCount,
    this.sampleRate,
    this.extras,
    this.etag,
    this.lastModified,
  });

  /// [url], parsed.
  Uri get uri => Uri.parse(url);

  /// Whether this medium stopped being fresh at [now]: an entry that
  /// expires at the very microsecond of [now] is expired.
  bool isExpiredAt(DateTime now) => !expiresAt.isAfter(now);
}
