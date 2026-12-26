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

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_database/schema_history.dart';
import 'package:fiber_database/testing.dart';
import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_network_media/files.dart';
import 'package:fiber_network_media/gen/database/schema.g.dart';
import 'package:fiber_network_media/gen/database/tables.g.dart';
import 'package:fiber_network_media/src/entry/drop_video_entries.dart';
import 'package:flutter_test/flutter_test.dart';

/// The module as published at the version given, its tables made by the
/// steps of the history up to it.
final class _PublishedModule extends DatabaseModule {
  final int _published;

  const _PublishedModule(this._published);

  @override
  ModuleName get name => NetworkMediaCacheTables.module.name;

  @override
  List<DatabaseMigration> get migrations => databaseHistory.versions
      .take(_published)
      .map(
        (published) => switch (published.step) {
          SqlSchemaStep(:final statements) => DatabaseMigration.sql(statements),
          _ => const DatabaseMigration.code(dropVideoEntries),
        },
      )
      .toList();
}

final DateTime _now = DateTime.now().toUtc();

/// Writes a row of a version before the kinds, as it stored it, with the
/// column `kind` of the version 1 when [kind] is given.
void _storeRow({required DatabaseLease lease, required Uri url, required String fileName, String? kind}) {
  final columns = [
    '"id"',
    '"url"',
    if (kind != null) '"kind"',
    '"content_type"',
    '"byte_size"',
    '"file_name"',
    '"width"',
    '"height"',
    '"blur_hash"',
    '"created_at"',
    '"last_used_at"',
    '"expires_at"',
  ];
  lease.database.execute(
    'INSERT INTO "network_media_cache_entries" (${columns.join(', ')}) '
    'VALUES (${List<String>.filled(columns.length, '?').join(', ')})',
    [
      MediaKey.of(url).value,
      url.toString(),
      ?kind,
      'image/png',
      3,
      fileName,
      4,
      4,
      'LEHV6nWB2yk8pyo0adR*.7kCMdnj',
      _now.microsecondsSinceEpoch,
      _now.microsecondsSinceEpoch,
      _now.add(const Duration(days: 30)).microsecondsSinceEpoch,
    ],
  );
}

void main() {
  test('the images an app kept before the kinds stay, as images, with their '
      'facts', () async {
    // Arrange
    final image = Uri.parse('https://example.com/cover.png');
    final lease = await Database.open(
      module: const _PublishedModule(2),
      database: inMemoryDatabase(),
      keys: MemoryKeyStore(),
    );
    addTearDown(lease.release);
    _storeRow(lease: lease, url: image, fileName: '${MediaKey.of(image).value}.png');

    // Act
    final entries = MediaEntries();
    await entries.initialize(isInMemory: true);
    addTearDown(entries.dispose);
    final kept = entries.url(image).get();

    // Assert
    expect(kept?.kind, MediaKind.image);
    expect(kept?.mimeType, 'image/png');
    expect(kept?.width, 4);
    expect(kept?.blurHash, 'LEHV6nWB2yk8pyo0adR*.7kCMdnj');
    expect(kept?.duration, isNull);
    expect(entries.usage(), const [MediaUsage(kind: MediaKind.image, count: 1, bytes: 3)]);
  });

  test('a cache of the version that kept videos drops their entries, and '
      'the sweep their files, and keeps its images', () async {
    // Arrange
    final video = Uri.parse('https://example.com/clip.mp4');
    final image = Uri.parse('https://example.com/cover.png');
    final videoKey = MediaKey.of(video).value;
    final imageKey = MediaKey.of(image).value;
    final lease = await Database.open(
      module: const _PublishedModule(1),
      database: inMemoryDatabase(),
      keys: MemoryKeyStore(),
    );
    addTearDown(lease.release);
    _storeRow(lease: lease, url: video, kind: 'video', fileName: '$videoKey.mp4');
    _storeRow(lease: lease, url: image, kind: 'image', fileName: '$imageKey.png');
    final folder = Directory.systemTemp.createTempSync('network_media_');
    addTearDown(() => folder.deleteSync(recursive: true));
    File('${folder.path}/$videoKey.mp4').writeAsBytesSync([1, 2, 3]);
    File('${folder.path}/$videoKey.frame').writeAsBytesSync([0]);
    File('${folder.path}/$imageKey.png').writeAsBytesSync([1, 2, 3]);
    final files = MediaFiles(() async => folder);
    await files.prepare();

    // Act
    final entries = MediaEntries();
    await entries.initialize(isInMemory: true);
    addTearDown(entries.dispose);
    await MediaEviction(entries: entries, files: files, kind: MediaKind.image, isInUse: (_) => false).sweepOrphans();

    // Assert
    expect(await files.fileNames(), [MediaFileName('$imageKey.png')]);
    expect(entries.key(MediaKey(videoKey)).get(), isNull);
    expect(entries.key(MediaKey(imageKey)).get()?.kind, MediaKind.image);
  });
}
