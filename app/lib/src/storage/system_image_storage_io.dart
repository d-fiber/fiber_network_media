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

import 'package:fiber_app_network_media/src/download/image_http_client.dart';
import 'package:fiber_app_network_media/src/storage/file_image_storage.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:fiber_network_media/caching.dart';
import 'package:fiber_network_media/files.dart';
import 'package:meta/meta.dart';

/// The storage of a device: files in `network_media_cache/`, inside the
/// folder the system may empty when it runs out of space, so that the
/// images never count as data of the user in a backup.
///
/// The folder is the one `MediaFiles.ofKind` gives the images, so the
/// services that clear the images delete these very files, and it keeps
/// the name it had before the kinds, so that the files an app already
/// holds stay where the entries of the table expect them.
@internal
ImageStorage systemImageStorage(ImageHttpClient client) => FileImageStorage.of(MediaFiles.ofKind(MediaKind.image));
