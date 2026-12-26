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

import 'package:fiber_services_network_media/fiber_services_network_media.dart';

final class StorageSettings {
  final Duration unusedFor;
  final int maxBytes;
  final NetworkMediaStore _store;

  const StorageSettings({required this._store, this.unusedFor = const Duration(days: 30), this.maxBytes = 200000000});

  List<MediaUsage> usage() => _store.usage();

  int get totalBytes => _store.all.totalBytes();

  List<StoredMedia> largest({int count = 5}) =>
      (_store.all.get()..sort((a, b) => b.byteSize.compareTo(a.byteSize))).take(count).toList();

  Future<void> clear({MediaKind? kind}) => switch (kind) {
    final kind? => _store.kind(kind).delete(),
    null => _store.all.delete(),
  };

  Future<void> remove(Uri url) => _store.url(url).delete();

  Future<void> trim() async {
    await _store.expired().delete();
    await _store.olderThan(age: unusedFor).delete();
    await _store.keepUnder(maxBytes: maxBytes);
  }

  Future<void> dispose() => _store.dispose();
}
