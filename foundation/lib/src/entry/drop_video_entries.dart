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

import 'package:fiber_database/fiber_database.dart';
import 'package:sqlite3/common.dart';

/// Brings the table of the entries to the images alone, the version 2 of
/// its module.
///
/// Before its rename to `network_image`, the image cache kept videos too.
/// Their entries are deleted here, with the columns only a video filled;
/// their files and first frames are then held by no entry, and the sweep
/// of the orphan files deletes them. The version 3 brings the kinds back
/// for every package, each row kept here becoming an image.
///
/// Never remove it: a device that still runs the version 1 runs it on its
/// way to the last version.
@MigrationStep(2)
void dropVideoEntries(CommonDatabase database) => database
  ..execute('DELETE FROM "network_media_cache_entries" WHERE "kind" = \'video\'')
  ..execute('ALTER TABLE "network_media_cache_entries" DROP COLUMN "kind"')
  ..execute('ALTER TABLE "network_media_cache_entries" DROP COLUMN "duration"')
  ..execute('ALTER TABLE "network_media_cache_entries" DROP COLUMN "frame_width"')
  ..execute('ALTER TABLE "network_media_cache_entries" DROP COLUMN "frame_height"');
