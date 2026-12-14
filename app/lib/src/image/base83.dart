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

import 'package:meta/meta.dart';

/// The 83 characters of the base the blurhash is written in, the digit of
/// value 0 first.
const String _alphabet =
    '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
    r'#$%*+,-.:;=?@[]^_{|}~';

/// [value] written with exactly [length] digits of base 83, the most
/// significant first.
@internal
String encodeBase83({required int value, required int length}) {
  final digits = StringBuffer();
  for (var position = length - 1; position >= 0; position--) {
    final digit = (value ~/ _power(position)) % 83;
    digits.write(_alphabet[digit]);
  }
  return digits.toString();
}

/// The value of [text] read as digits of base 83, `null` when one of its
/// characters is not one of them.
@internal
int? decodeBase83(String text) {
  var value = 0;
  for (final unit in text.codeUnits) {
    final digit = _alphabet.indexOf(String.fromCharCode(unit));
    if (digit < 0) return null;
    value = value * 83 + digit;
  }
  return value;
}

/// Whether every character of [text] is a digit of base 83.
@internal
bool isBase83(String text) => text.codeUnits.every((unit) => _alphabet.contains(String.fromCharCode(unit)));

int _power(int exponent) {
  var result = 1;
  for (var i = 0; i < exponent; i++) {
    result *= 83;
  }
  return result;
}
