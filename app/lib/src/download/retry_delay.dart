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

import 'package:clock/clock.dart';
import 'package:http_parser/http_parser.dart';
import 'package:meta/meta.dart';

/// The most whole seconds a `Duration` holds.
const int _longestSeconds = 9223372036854;

/// The wait a `Retry-After` of [header] asks, written as a count of seconds
/// or as a date, `null` without one or when it cannot be read.
///
/// A date already past asks no wait at all, and a count of seconds past
/// what a `Duration` holds asks the longest one.
///
/// ```dart
/// retryDelayOf('120'); // 2 minutes
/// retryDelayOf('Mon, 02 Nov 2026 10:00:00 GMT'); // until then
/// ```
@internal
Duration? retryDelayOf(String? header) {
  if (header == null) return null;
  final seconds = int.tryParse(header.trim());
  if (seconds != null)
    return seconds < 0 ? null : Duration(seconds: seconds < _longestSeconds ? seconds : _longestSeconds);
  try {
    final wait = parseHttpDate(header).difference(clock.now());
    return wait.isNegative ? Duration.zero : wait;
  } on FormatException {
    return null;
  }
}
