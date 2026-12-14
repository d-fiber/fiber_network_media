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

import 'package:fiber_network_media/src/entry/media_key.dart';
import 'package:fiber_network_media/src/kind/media_kind.dart';

/// The extensions a MIME type gives the file of a medium, so that a file
/// of the cache folder opened by hand, as when a developer looks into it,
/// opens in the right viewer.
const Map<String, String> _extensionOfType = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/gif': 'gif',
  'image/webp': 'webp',
  'image/bmp': 'bmp',
  'image/heic': 'heic',
  'image/heif': 'heif',
  'image/avif': 'avif',
  'image/svg+xml': 'svg',
  'video/mp4': 'mp4',
  'video/webm': 'webm',
  'video/quicktime': 'mov',
  'video/x-matroska': 'mkv',
  'audio/mpeg': 'mp3',
  'audio/mp4': 'm4a',
  'audio/aac': 'aac',
  'audio/ogg': 'ogg',
  'audio/opus': 'opus',
  'audio/wav': 'wav',
  'audio/flac': 'flac',
  'application/pdf': 'pdf',
  'text/plain': 'txt',
  'text/csv': 'csv',
};

/// An extension read from the path of a URL: short, lowercase letters and
/// digits only, so that a query or a strange path never ends up in a name.
final RegExp _extensionPattern = RegExp(r'^[a-z0-9]{1,5}$');

/// The name of a file of a cache folder: the key of its medium, a dot,
/// then the extension of what the file holds.
///
/// Every file starts with the [MediaKey] of its medium, so the key of any
/// file found in the folder is read back from its name, as the sweep of the
/// files no entry holds does. A download not finished yet ends with
/// [partSuffix] after the name it will have.
///
/// ```dart
/// MediaFileName.of(
///   key: key,
///   url: url,
///   mimeType: 'video/mp4',
///   kind: MediaKind.video,
/// ); // '3f2a...9c.mp4'
/// ```
extension type const MediaFileName(String value) implements Object {
  /// What follows the name of a file still being downloaded.
  static const String partSuffix = '.part';

  /// The name of the medium [key] of [kind], downloaded from [url] as
  /// [mimeType]: the key, then the extension of the type, else of the
  /// URL, else the fallback of the kind, such as `img` for an image.
  factory MediaFileName.of({
    required MediaKey key,
    required Uri url,
    required String? mimeType,
    required MediaKind kind,
  }) {
    final type = mimeType?.split(';').first.trim().toLowerCase();
    final extension = _extensionOfType[type] ?? _extensionOfPath(url) ?? kind.fallbackExtension;
    return MediaFileName('${key.value}.$extension');
  }

  /// The name of the partial file this medium is downloaded to before it
  /// is whole.
  MediaFileName get part => MediaFileName('$value$partSuffix');

  /// Whether this names a partial file.
  bool get isPart => value.endsWith(partSuffix);

  /// The key of the medium this file belongs to, `null` for a name the
  /// cache did not write.
  MediaKey? get key {
    final dot = value.indexOf('.');
    return dot > 0 ? MediaKey(value.substring(0, dot)) : null;
  }
}

String? _extensionOfPath(Uri url) {
  final last = url.pathSegments.isEmpty ? '' : url.pathSegments.last;
  final dot = last.lastIndexOf('.');
  final extension = dot < 0 ? '' : last.substring(dot + 1).toLowerCase();
  return _extensionPattern.hasMatch(extension) ? extension : null;
}
