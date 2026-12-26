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

/// The services side of the media an app fetches from the network: what
/// is stored, the room it takes, and the deletions on demand.
///
/// The app stores the images by itself, through
/// `fiber_app_network_media`; this library lets the services list them,
/// count them and delete them, with the app told to forget what it
/// decoded.
///
/// ```dart
/// final store = NetworkMediaStore();
/// await store.initialize();
/// for (final usage in store.usage()) {
///   print('${usage.kind.name}: ${usage.bytes} bytes');
/// }
/// await store.olderThan(age: const Duration(days: 30)).delete();
/// await store.dispose();
/// ```
library;

export 'package:fiber_network_media/fiber_network_media.dart'
    show MediaKind, MediaUsage, NotInitializedError, Observable;
export 'package:fiber_services_network_media/src/store/network_media_store.dart' show NetworkMediaStore;
export 'package:fiber_services_network_media/src/store/stored_media.dart';
export 'package:fiber_services_network_media/src/store/stored_media_selection.dart'
    show StoredMediaAtUrl, StoredMediaSelection;
