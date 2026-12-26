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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:meta/meta.dart';

/// Where the bytes of a cached image are read from.
///
/// On Android, iOS, macOS, Windows and Linux, the bytes are a file in the
/// cache folder of the app. A browser has no file system the app can write
/// to, so the image stays at its URL, and the HTTP cache of the browser
/// keeps it as the server allows.
///
/// ```dart
/// final provider = switch (image.location) {
///   LocalImageFile(:final path) => FileImage(File(path)),
///   RemoteImage(:final url) => NetworkImage(url.toString()),
/// };
/// ```
@immutable
sealed class ImageLocation {
  const ImageLocation();
}

/// An image kept as a file on the device.
final class LocalImageFile extends ImageLocation with Parity {
  /// The absolute path of the file, in the cache folder of the app.
  final String path;

  /// The file at [path].
  const LocalImageFile(this.path);

  @override
  void props(ParityProps props) => props..value(name: 'path', value: path);
}

/// An image read from its URL each time, as in a browser.
final class RemoteImage extends ImageLocation with Parity {
  /// The URL the image was asked for.
  final Uri url;

  /// The image at [url].
  const RemoteImage(this.url);

  @override
  void props(ParityProps props) => props..value(name: 'url', value: url);
}
