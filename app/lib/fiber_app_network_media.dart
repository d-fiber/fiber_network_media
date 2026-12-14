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

/// The images of URLs in an app: downloaded once, kept on the device with
/// their blurhash, and drawn by `NetworkImageView` or `CachedImageProvider`.
///
/// This is the app side of network_media. The app shows and stores the
/// images; listing, counting and clearing what is stored belongs to the
/// services, through `fiber_services_network_media`. Both read the same
/// table and the same folder, kept by `fiber_network_media`.
///
/// The app starts the cache in `main`:
///
/// ```dart
/// void main() {
///   NetworkImageCache.configure(ttl: const Duration(days: 7));
///   NetworkImageCache.initialize();
///   runApp(MaterialApp(home: NetworkImageView(url: url, height: 200)));
/// }
/// ```
library;

export 'package:fiber_app_network_media/src/cache/image_cancellation.dart';
export 'package:fiber_app_network_media/src/cache/network_image_cache.dart' show NetworkImageCache;
export 'package:fiber_app_network_media/src/cache/network_image_cache_options.dart';
export 'package:fiber_app_network_media/src/controller/image_download_controller.dart';
export 'package:fiber_app_network_media/src/controller/image_download_state.dart';
export 'package:fiber_app_network_media/src/controller/image_download_status.dart';
export 'package:fiber_app_network_media/src/controller/network_image_view_controller.dart';
export 'package:fiber_app_network_media/src/download/download_progress.dart';
export 'package:fiber_app_network_media/src/errors/network_image_error_code.dart';
export 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
export 'package:fiber_app_network_media/src/image/blur_hash.dart';
export 'package:fiber_app_network_media/src/image/cached_image.dart';
export 'package:fiber_app_network_media/src/image/image_location.dart';
export 'package:fiber_app_network_media/src/image/rgba_pixels.dart';
export 'package:fiber_app_network_media/src/widgets/blur_hash_image.dart';
export 'package:fiber_app_network_media/src/widgets/cached_image_provider.dart';
export 'package:fiber_app_network_media/src/widgets/network_image_error_builder.dart';
export 'package:fiber_app_network_media/src/widgets/network_image_view.dart';
