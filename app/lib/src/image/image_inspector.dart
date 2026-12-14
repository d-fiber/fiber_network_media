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

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fiber_app_network_media/src/errors/network_image_exception.dart';
import 'package:fiber_app_network_media/src/image/background_blur_hash.dart';
import 'package:fiber_app_network_media/src/image/blur_hash.dart';
import 'package:fiber_app_network_media/src/image/image_facts.dart';
import 'package:fiber_app_network_media/src/image/image_location.dart';
import 'package:fiber_app_network_media/src/image/rgba_pixels.dart';
import 'package:fiber_app_network_media/src/storage/image_storage.dart';
import 'package:meta/meta.dart';

/// Reads the size and computes the blurhash of an image just kept.
///
/// The image is decoded by the engine of Flutter, on its own threads, to
/// at most [sampleSide] pixels on its longest side: the header gives the
/// size, and the small picture gives the blurhash, computed by [encode] in
/// a background isolate. A picture of tens of megapixels therefore costs
/// a few milliseconds and no memory to speak of.
@internal
final class ImageInspector {
  /// The longest side of the picture a blurhash is computed from: a
  /// blurhash of 4 by 3 components holds no detail that more pixels would
  /// show.
  static const int sampleSide = 32;

  /// Where the images are read from.
  final ImageStorage storage;

  /// Computes a blurhash away from the UI isolate.
  final BlurHashEncoder encode;

  /// An inspector reading the files of [storage], encoding with [encode].
  const ImageInspector({required this.storage, required this.encode});

  /// The size and the blurhash of the image of [url] kept at [location],
  /// whose blurhash is [knownBlurHash] when the app or the server gave a
  /// valid one, computed otherwise.
  ///
  /// Throws a `NetworkImageException` of code `undecodable` when the bytes
  /// are not an image the engine decodes.
  Future<ImageFacts> inspect({
    required Uri url,
    required ImageLocation location,
    required BlurHash? knownBlurHash,
  }) async {
    final descriptor = await _undecodableUnless(url: url, reading: () => _descriptorOf(location));
    try {
      return await _undecodableUnless(
        url: url,
        reading: () async => ImageFacts(
          width: descriptor.width,
          height: descriptor.height,
          blurHash: knownBlurHash ?? await _blurHashOf(descriptor: descriptor, url: url),
        ),
      );
    } finally {
      descriptor.dispose();
    }
  }

  Future<ui.ImageDescriptor> _descriptorOf(ImageLocation location) async {
    final buffer = await storage.read(location);
    try {
      return await ui.ImageDescriptor.encoded(buffer);
    } finally {
      buffer.dispose();
    }
  }

  Future<BlurHash> _blurHashOf({required ui.ImageDescriptor descriptor, required Uri url}) async {
    final scale = math.min(1, sampleSide / math.max(descriptor.width, descriptor.height));
    final codec = await descriptor.instantiateCodec(
      targetWidth: math.max(1, (descriptor.width * scale).round()),
      targetHeight: math.max(1, (descriptor.height * scale).round()),
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        return await encode(await _pixelsOf(image: image, url: url));
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  static Future<RgbaPixels> _pixelsOf({required ui.Image image, required Uri url}) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (data == null) {
      throw NetworkImageException.undecodable(
        url: url,
        cause: 'the engine gave no pixel',
        causeStackTrace: StackTrace.current,
      );
    }
    return RgbaPixels(
      width: image.width,
      height: image.height,
      bytes: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  /// What [reading] gives, any failure but a `NetworkImageException` told
  /// as the code `undecodable`.
  static Future<T> _undecodableUnless<T>({required Uri url, required Future<T> Function() reading}) async {
    try {
      return await reading();
    } on NetworkImageException {
      rethrow;
    } on Object catch (error, stackTrace) {
      throw NetworkImageException.undecodable(url: url, cause: error, causeStackTrace: stackTrace);
    }
  }
}
