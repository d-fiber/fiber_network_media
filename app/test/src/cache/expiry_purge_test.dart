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

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/cache_harness.dart';
import '../../support/eventually.dart';

final DateTime _start = DateTime.utc(2026, 11, 2, 10);

const int _entries = 10000;

void _storeExpired(CacheHarness harness) {
  final rows = [
    for (var i = 0; i < _entries; i++)
      MediaEntry(
        id: MediaKey('$i'.padLeft(64, '0')),
        url: 'https://example.com/$i.png',
        byteSize: 1,
        fileName: MediaFileName('${'$i'.padLeft(64, '0')}.png'),
        createdAt: _start,
        lastUsedAt: _start,
        expiresAt: _start.add(const Duration(days: 1)),
      ),
  ];
  harness.entries.all.save(rows);
  for (final row in rows) {
    File('${harness.folder.path}/${row.fileName.value}').writeAsBytesSync([1]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ten thousand expired media and their files are deleted in the background', () async {
    // Arrange
    final harness = await CacheHarness.start();
    _storeExpired(harness);
    final stopwatch = Stopwatch();

    // Act
    await withClock(Clock.fixed(_start.add(const Duration(days: 2))), () async {
      await harness.restart();
      stopwatch.start();
      harness.cache.peek(Uri.parse('https://example.com/0.png'));
      await eventually(
        condition: () => harness.entries.all.count() == 0 && harness.fileNames.isEmpty,
        within: const Duration(seconds: 60),
      );
      stopwatch.stop();
    });

    // Assert
    debugPrint('Purge of $_entries expired media and files: ${stopwatch.elapsedMilliseconds} ms');
    expect(harness.fileNames, isEmpty);
  });

  test('the media not expired yet are kept by the purge', () async {
    // Arrange
    final harness = await CacheHarness.start();
    _storeExpired(harness);

    // Act
    await withClock(Clock.fixed(_start), () async {
      await harness.restart();
      harness.cache.peek(Uri.parse('https://example.com/0.png'));
      await pumpEventQueue(times: 200);
    });

    // Assert
    expect(harness.entries.all.count(), _entries);
  });
}
