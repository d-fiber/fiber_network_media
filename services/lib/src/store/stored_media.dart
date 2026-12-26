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

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:meta/meta.dart';

/// One medium kept on the device, as a screen of the services lists it:
/// where it came from, what it is, the room it takes and its dates.
///
/// The selections of `NetworkMediaStore` give them, to show what the app keeps or
/// to pick one to remove:
///
/// ```dart
/// for (final media in store.kind(MediaKind.image).get()) {
///   print('${media.url}: ${media.byteSize} bytes, used ${media.lastUsedAt}');
/// }
/// ```
@immutable
final class StoredMedia {
  /// The URL the medium was asked for, before any redirect, which
  /// `NetworkMediaStore.url` takes back.
  final Uri url;

  /// What the medium is: an image, a video, a sound, a document or
  /// anything else.
  final MediaKind kind;

  /// The `Content-Type` the server sent, such as `image/png`, `null` when
  /// it sent none.
  final String? mimeType;

  /// The size of the file, in bytes, 0 when the bytes are kept elsewhere,
  /// as by a browser.
  final int byteSize;

  /// When the medium was first stored.
  final DateTime createdAt;

  /// When the app last showed or played the medium.
  final DateTime lastUsedAt;

  /// When the medium stops being given without asking the server again,
  /// and may be deleted.
  final DateTime expiresAt;

  /// The medium of [url], of [kind], [byteSize] bytes long.
  const StoredMedia({
    required this.url,
    required this.kind,
    required this.byteSize,
    required this.createdAt,
    required this.lastUsedAt,
    required this.expiresAt,
    this.mimeType,
  });

  /// The medium [entry] describes.
  StoredMedia.of(MediaEntry entry)
    : this(
        url: entry.uri,
        kind: entry.kind,
        mimeType: entry.mimeType,
        byteSize: entry.byteSize,
        createdAt: entry.createdAt,
        lastUsedAt: entry.lastUsedAt,
        expiresAt: entry.expiresAt,
      );

  @override
  bool operator ==(Object other) =>
      other is StoredMedia &&
      other.url == url &&
      other.kind == kind &&
      other.mimeType == mimeType &&
      other.byteSize == byteSize &&
      other.createdAt == createdAt &&
      other.lastUsedAt == lastUsedAt &&
      other.expiresAt == expiresAt;

  @override
  int get hashCode => Object.hash(url, kind, mimeType, byteSize, createdAt, lastUsedAt, expiresAt);

  @override
  String toString() => 'StoredMedia(${kind.name} $url, $byteSize bytes)';
}
