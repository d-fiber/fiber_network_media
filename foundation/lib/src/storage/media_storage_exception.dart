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

import 'package:fiber_network_media/src/entry/media_file_name.dart';
import 'package:fiber_network_media/src/storage/media_storage_error_code.dart';
import 'package:meta/meta.dart';

/// Why the files of the media could not be kept: [code] tells the case,
/// [cause] what the system threw.
///
/// A package that keeps media turns it into its own error, so that its
/// callers never see this one:
///
/// ```dart
/// try {
///   await files.write(fileName: name, bytes: body);
/// } on MediaStorageException catch (error, stackTrace) {
///   throw VideoException.storage(cause: error, stackTrace: stackTrace);
/// }
/// ```
@immutable
final class MediaStorageException implements Exception {
  /// What went wrong.
  final MediaStorageErrorCode code;

  /// The file concerned, `null` when the error is about the folder.
  final MediaFileName? fileName;

  /// What the system threw, `null` when nothing was thrown.
  final Object? cause;

  /// Where [cause] was thrown, `null` with it.
  final StackTrace? causeStackTrace;

  /// The error of [code] about [fileName], caused by [cause].
  const MediaStorageException({required this.code, this.fileName, this.cause, this.causeStackTrace});

  @override
  String toString() => switch (code) {
    MediaStorageErrorCode.notPrepared => 'MediaStorageException: the files are used before prepare() succeeded.',
    MediaStorageErrorCode.noFolder =>
      'MediaStorageException: the folder of the files could not be created: '
          '$cause',
    MediaStorageErrorCode.write =>
      'MediaStorageException: ${fileName?.value} could not be written: '
          '$cause',
  };
}
