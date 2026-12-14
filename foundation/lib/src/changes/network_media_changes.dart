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

import 'package:fiber_network_media/src/changes/media_removal.dart';

/// The signal between the services, which delete stored media, and the
/// app, which may still hold them in memory.
///
/// The app and the services of an app run in the same process and
/// share the table of media. The table is always read again, so a deleted
/// row is never given back. What the app decoded and keeps in memory is
/// not read again: without this signal, an image the services cleared
/// would stay on screen from memory, and its next request would not reach
/// the device. The services announce each deletion once its rows and its
/// files are gone; the app listens for as long as it runs.
///
/// A listener runs before [announce] returns, so the app forgets the media
/// before the services tell the user they are gone.
///
/// ```dart
/// final subscription = NetworkMediaChanges.removals.listen((removal) {
///   print('${removal.entries.length} media removed');
/// });
/// NetworkMediaChanges.announce(MediaRemoval(deleted));
/// await subscription.cancel();
/// ```
// ignore: avoid_classes_with_only_static_members
abstract final class NetworkMediaChanges {
  static final StreamController<MediaRemoval> _removals = StreamController<MediaRemoval>.broadcast(sync: true);

  /// Every removal announced from now on, as long as the subscription
  /// runs. A removal announced before the listen is not replayed.
  static Stream<MediaRemoval> get removals => _removals.stream;

  /// Tells every listener of [removals] that the media of [removal] are
  /// gone. A removal without any entry tells no one.
  static void announce(MediaRemoval removal) {
    if (removal.entries.isNotEmpty) {
      _removals.add(removal);
    }
  }
}
