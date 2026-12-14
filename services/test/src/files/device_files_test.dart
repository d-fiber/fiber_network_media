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

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_network_media/files.dart';
import 'package:fiber_services_network_media/src/files/device_files_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

final class _CacheFolder extends PathProviderPlatform with MockPlatformInterfaceMixin {
  final String path;

  _CacheFolder(this.path);

  @override
  Future<String?> getApplicationCachePath() async => path;
}

void main() {
  late Directory cache;
  late PathProviderPlatform platform;

  setUp(() {
    cache = Directory.systemTemp.createTempSync('device_files_');
    platform = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _CacheFolder(cache.path);
  });

  tearDown(() {
    PathProviderPlatform.instance = platform;
    cache.deleteSync(recursive: true);
  });

  test('the files of a kind are listed and deleted in the folder of that kind', () async {
    // Arrange
    final folder = Directory('${cache.path}/${MediaFiles.folderOf(MediaKind.video)}')..createSync();
    File('${folder.path}/a.vid').writeAsStringSync('a');
    File('${folder.path}/b.vid').writeAsStringSync('b');
    final files = deviceFilesOf(MediaKind.video);

    // Act
    await files.delete(const [MediaFileName('a.vid')]);

    // Assert
    expect(await files.fileNames(), const [MediaFileName('b.vid')]);
  });
}
