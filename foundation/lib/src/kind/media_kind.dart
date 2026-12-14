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

/// What a cached medium is: an image, a video, a sound, a document, or
/// anything else.
///
/// Every entry of the table carries its kind, so that the packages that
/// share the table count, evict and clear their own media only: the images
/// of `network_image` never push a video out, and a video player never
/// clears the avatars of a list.
///
/// The kind is usually read from the `Content-Type` the server sent, and
/// from the extension of the URL when it sent none:
///
/// ```dart
/// MediaKind.ofMimeType('video/mp4'); // MediaKind.video
/// MediaKind.ofUrl(Uri.parse('https://example.com/a.mp3')); // MediaKind.audio
/// ```
enum MediaKind {
  /// A still or animated picture: JPEG, PNG, GIF, WebP, AVIF, HEIC...
  image('img'),

  /// A moving picture, with or without sound: MP4, WebM, QuickTime...
  video('vid'),

  /// A sound alone: MP3, AAC, Ogg, WAV, FLAC...
  audio('aud'),

  /// A document read page by page or as text: PDF, text, office files...
  document('doc'),

  /// Anything the other kinds do not describe.
  other('bin');

  /// The extension of a file of this kind when neither the type nor the
  /// URL gives one.
  final String fallbackExtension;

  const MediaKind(this.fallbackExtension);

  /// The kind of the MIME type [mimeType], such as `image/png` or
  /// `video/mp4; codecs="avc1"`, [other] when it is `null` or unknown.
  static MediaKind ofMimeType(String? mimeType) {
    final type = mimeType?.split(';').first.trim().toLowerCase() ?? '';
    final family = type.split('/').first;
    return switch (family) {
      'image' => image,
      'video' => video,
      'audio' => audio,
      'text' => document,
      _ when _documentTypes.contains(type) => document,
      _ => other,
    };
  }

  /// The kind the extension of the path of [url] tells, [other] when it
  /// has none or an unknown one.
  static MediaKind ofUrl(Uri url) {
    final last = url.pathSegments.isEmpty ? '' : url.pathSegments.last;
    final dot = last.lastIndexOf('.');
    final extension = dot < 0 ? '' : last.substring(dot + 1).toLowerCase();
    return _kindOfExtension[extension] ?? other;
  }

  /// The kind of a medium the server sent as [mimeType] from [url]: the
  /// kind of the type, else the kind of the extension of the URL.
  static MediaKind of({required String? mimeType, required Uri url}) => switch (ofMimeType(mimeType)) {
    other => ofUrl(url),
    final kind => kind,
  };
}

/// The types of the `application/` family that hold a document.
const List<String> _documentTypes = [
  'application/pdf',
  'application/rtf',
  'application/epub+zip',
  'application/msword',
  'application/vnd.ms-excel',
  'application/vnd.ms-powerpoint',
  'application/vnd.oasis.opendocument.text',
  'application/vnd.oasis.opendocument.spreadsheet',
  'application/vnd.oasis.opendocument.presentation',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation',
];

/// The kinds the extension of a URL tells.
const Map<String, MediaKind> _kindOfExtension = {
  'jpg': MediaKind.image,
  'jpeg': MediaKind.image,
  'png': MediaKind.image,
  'gif': MediaKind.image,
  'webp': MediaKind.image,
  'bmp': MediaKind.image,
  'heic': MediaKind.image,
  'heif': MediaKind.image,
  'avif': MediaKind.image,
  'svg': MediaKind.image,
  'mp4': MediaKind.video,
  'm4v': MediaKind.video,
  'mov': MediaKind.video,
  'webm': MediaKind.video,
  'mkv': MediaKind.video,
  'm3u8': MediaKind.video,
  'mp3': MediaKind.audio,
  'm4a': MediaKind.audio,
  'aac': MediaKind.audio,
  'ogg': MediaKind.audio,
  'oga': MediaKind.audio,
  'opus': MediaKind.audio,
  'wav': MediaKind.audio,
  'flac': MediaKind.audio,
  'pdf': MediaKind.document,
  'txt': MediaKind.document,
  'md': MediaKind.document,
  'csv': MediaKind.document,
  'rtf': MediaKind.document,
  'epub': MediaKind.document,
  'doc': MediaKind.document,
  'docx': MediaKind.document,
  'xls': MediaKind.document,
  'xlsx': MediaKind.document,
  'ppt': MediaKind.document,
  'pptx': MediaKind.document,
  'odt': MediaKind.document,
  'ods': MediaKind.document,
  'odp': MediaKind.document,
};
