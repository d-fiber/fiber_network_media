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

import 'package:meta/meta.dart';

/// The end of a future, heard from any zone.
///
/// An error never crosses from one error zone to another: a listener of
/// another zone is never called, and the error is reported as uncaught in
/// the zone of the future. An image download runs in the zone of the widget
/// that asked for it, while `NetworkImageCache.dispose` may run in another,
/// as the tear-down of a widget test does: waiting there for the download
/// itself would never end. A value crosses zones, so this signal does.
@internal
extension SettledFutureExtension on Future<Object?> {
  /// Completes with no value once this future completed, with a value or
  /// an error.
  ///
  /// Call it in the zone of this future, as soon as the future exists, so
  /// that its error is heard where it belongs.
  Future<void> get settled {
    final settled = Completer<void>();
    then<void>((_) => settled.complete(), onError: (Object _) => settled.complete()).ignore();
    return settled.future;
  }
}
