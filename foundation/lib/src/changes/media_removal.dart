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

import 'package:fiber_network_media/src/entry/media_entry.dart';
import 'package:fiber_network_media/src/kind/media_kind.dart';
import 'package:meta/meta.dart';

/// The media the services just deleted, entries and files, as
/// `NetworkMediaChanges` announces them.
///
/// The app keeps some media in memory after reading them from the device,
/// such as the decoded pictures of `network_image`. A screen of the
/// services that clears the cache deletes the rows and the files, then
/// announces them here, so that the app drops what it still holds and
/// downloads them again when they are next asked.
///
/// ```dart
/// NetworkMediaChanges.removals.listen((removal) {
///   for (final url in removal.urlsOf(MediaKind.image)) {
///     forgetDecoded(url);
///   }
/// });
/// ```
@immutable
final class MediaRemoval {
  /// The entries deleted, of every kind, as they were stored.
  final List<MediaEntry> entries;

  /// The removal of [entries].
  const MediaRemoval(this.entries);

  /// The URLs of the entries of [kind] deleted.
  List<Uri> urlsOf(MediaKind kind) => [
    for (final entry in entries)
      if (entry.kind == kind) entry.uri,
  ];
}
