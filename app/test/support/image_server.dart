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

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Answers one request of an [ImageServer].
typedef ImageRoute = Future<void> Function(HttpRequest request);

/// A request an [ImageServer] received.
final class SeenRequest {
  /// The path asked for.
  final String path;

  /// The headers sent, by lowercase name.
  final Map<String, String> headers;

  /// The request of [path] with [headers].
  const SeenRequest({required this.path, required this.headers});
}

/// A real HTTP server on the loopback interface, whose answer to each path
/// a test chooses.
final class ImageServer {
  final HttpServer _server;
  final Map<String, ImageRoute> _routes = {};

  /// Every request received, the first first.
  final List<SeenRequest> requests = [];

  ImageServer._(this._server) {
    _server.listen(_answer);
  }

  /// Starts a server on a free port of the loopback interface.
  static Future<ImageServer> start() async => ImageServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  /// The URL of [path] on this server.
  Uri url(String path) => Uri.parse('http://127.0.0.1:${_server.port}$path');

  /// Answers [path] with [route].
  void route({required String path, required ImageRoute route}) => _routes[path] = route;

  /// Answers [path] with [bytes], status 200, and the headers given.
  void serveBytes({
    required String path,
    required Uint8List bytes,
    String contentType = 'image/png',
    Map<String, String> headers = const {},
  }) => route(
    path: path,
    route: (request) async {
      request.response
        ..statusCode = 200
        ..headers.contentType = ContentType.parse(contentType)
        ..contentLength = bytes.length;
      headers.forEach(request.response.headers.set);
      request.response.add(bytes);
      await request.response.close();
    },
  );

  /// How many requests asked for [path].
  int countOf(String path) => requests.where((request) => request.path == path).length;

  /// Stops the server.
  Future<void> close() => _server.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final headers = <String, String>{};
    request.headers.forEach((name, values) => headers[name] = values.join(','));
    requests.add(SeenRequest(path: request.uri.path, headers: headers));
    final route = _routes[request.uri.path];
    try {
      if (route == null) {
        request.response.statusCode = 404;
        await request.response.close();
        return;
      }
      await route(request);
    } on Object {
      return;
    }
  }
}
