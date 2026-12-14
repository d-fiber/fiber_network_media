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

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// A GIF of 8 by 6 pixels and two frames, red then blue, made by Pillow.
final Uint8List animatedGif = base64Decode(
  'R0lGODlhCAAGAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQACgAAACwAAAAA'
  'CAAGAAAIDgABCBxIsKDBgwgTDgwIACH5BAEKAAEALAAAAAAIAAYAgQAA/wAAAAAAAAAAAAgOAAEI'
  'HEiwoMGDCBMODAgAOw==',
);

/// A lossless WebP of 8 by 6 pixels and two frames, red then blue, made by
/// Pillow.
final Uint8List animatedWebp = base64Decode(
  'UklGRoQAAABXRUJQVlA4WAoAAAACAAAABwAABQAAQU5JTQYAAAAAAAAAAABBTk1GKAAAAAAAAAAA'
  'AAcAAAUAAGQAAAJWUDhMDwAAAC8HQAEABxD9j/4HIqL/AQBBTk1GKAAAAAAAAAAAAAcAAAUAAGQA'
  'AABWUDhMDwAAAC8HQAEABxDR//4HIqL/AQA=',
);

/// A JPEG stored as 16 by 8 pixels, left half red, right half blue, whose
/// EXIF orientation 6 asks to turn it a quarter clockwise: 8 by 16 shown.
final Uint8List rotatedJpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQAAAQABAAD/4QAiRXhpZgAATU0AKgAAAAgAAQESAAMAAAABAAYAAAAAAAD/'
  '2wBDAAIBAQEBAQIBAQECAgICAgQDAgICAgUEBAMEBgUGBgYFBgYGBwkIBgcJBwYGCAsICQoKCgoK'
  'BggLDAsKDAkKCgr/2wBDAQICAgICAgUDAwUKBwYHCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoK'
  'CgoKCgoKCgoKCgoKCgoKCgoKCgoKCgr/wAARCAAIABADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEA'
  'AAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJx'
  'FDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNk'
  'ZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJ'
  'ytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQF'
  'BgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMz'
  'UvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
  'eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna'
  '4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD4vr5Door+qP2Zf/NV/wDcj/7uH9qftDP+'
  'aZ/7nf8A3UP/2Q==',
);

/// A PNG of [width] by [height] pixels, transparent but for a red square in
/// its top left quarter.
Future<Uint8List> transparentPngOf({required int width, required int height}) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
      .drawRect(ui.Rect.fromLTWH(0, 0, width / 2, height / 2), ui.Paint()..color = const ui.Color(0xFFFF0000));
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data?.buffer.asUint8List() ?? Uint8List(0);
}

/// A valid gray PNG of [side] by [side] pixels, written by hand so that a
/// picture of tens of megapixels takes a fraction of a second to make.
Uint8List grayPngOf(int side) {
  final row = Uint8List(side + 1);
  final rows = BytesBuilder(copy: false);
  for (var y = 0; y < side; y++) {
    rows.add(row);
  }
  final header = ByteData(13)
    ..setUint32(0, side)
    ..setUint32(4, side)
    ..setUint8(8, 8)
    ..setUint8(9, 0);
  return Uint8List.fromList([
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    ..._chunk(type: 'IHDR', data: header.buffer.asUint8List()),
    ..._chunk(type: 'IDAT', data: ZLibEncoder(level: 1).convert(rows.takeBytes())),
    ..._chunk(type: 'IEND', data: const []),
  ]);
}

/// A PNG that announces [side] by [side] pixels and holds almost none.
Uint8List truncatedHugePngOf(int side) {
  final whole = grayPngOf(16);
  final header = ByteData(13)
    ..setUint32(0, side)
    ..setUint32(4, side)
    ..setUint8(8, 8)
    ..setUint8(9, 0);
  return Uint8List.fromList([
    ...whole.sublist(0, 8),
    ..._chunk(type: 'IHDR', data: header.buffer.asUint8List()),
    ..._chunk(type: 'IDAT', data: ZLibEncoder().convert(Uint8List(64))),
    ..._chunk(type: 'IEND', data: const []),
  ]);
}

List<int> _chunk({required String type, required List<int> data}) {
  final typed = [...ascii.encode(type), ...data];
  final length = ByteData(4)..setUint32(0, data.length);
  final crc = ByteData(4)..setUint32(0, _crc32(typed));
  return [...length.buffer.asUint8List(), ...typed, ...crc.buffer.asUint8List()];
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var k = 0; k < 8; k++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
