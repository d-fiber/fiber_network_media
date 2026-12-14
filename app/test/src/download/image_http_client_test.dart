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

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:fiber_app_network_media/src/download/image_http_client.dart';
import 'package:fiber_app_network_media/src/download/image_version.dart';
import 'package:fiber_app_network_media/src/download/server_answer.dart';
import 'package:fiber_app_network_media/src/download/server_query.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../support/image_server.dart';

const Duration _timeout = Duration(milliseconds: 300);

Future<List<int>> _bodyOf(ServerAnswer answer) async {
  final received = <int>[];
  if (answer case ImageBody(:final bytes)) {
    await bytes.forEach(received.addAll);
  }
  return received;
}

Matcher _failsWith(NetworkImageErrorCode code) =>
    throwsA(isA<NetworkImageException>().having((error) => error.code, 'code', code));

void main() {
  late ImageServer server;
  late http.Client client;
  late ImageHttpClient downloader;

  setUp(() async {
    server = await ImageServer.start();
    client = http.Client();
    downloader = ImageHttpClient(
      client: client,
      options: const NetworkImageCacheOptions(
        timeout: _timeout,
        headers: {'authorization': 'Bearer token'},
        blurHashHeader: 'X-Blurhash',
      ),
    );
  });

  tearDown(() async {
    client.close();
    await server.close();
  });

  Future<ServerAnswer> fetch({required String path, ImageVersion? stale}) => downloader.send(
    query: ServerQuery.of(url: server.url(path), stale: stale, partial: null),
    abort: Completer<void>().future,
  );

  test('a 200 streams the body with its headers', () async {
    // Arrange
    server.serveBytes(
      path: '/a.png',
      bytes: Uint8List.fromList(List<int>.generate(100000, (i) => i % 256)),
      headers: const {'etag': '"v1"', 'x-blurhash': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
    );

    // Act
    final response = await fetch(path: '/a.png');

    // Assert
    expect(response, isA<ImageBody>());
    final fetched = response as ImageBody;
    expect(fetched.totalBytes, 100000);
    expect(fetched.contentType, 'image/png');
    expect(fetched.version.etag, '"v1"');
    expect(fetched.blurHash, 'LEHV6nWB2yk8pyo0adR*.7kCMdnj');
    expect(await _bodyOf(response), hasLength(100000));
    expect(server.requests.single.headers['authorization'], 'Bearer token');
  });

  test('a 404 fails with its status', () async {
    // Act
    final fetching = fetch(path: '/missing.png');

    // Assert
    await expectLater(
      fetching,
      throwsA(
        isA<NetworkImageException>()
            .having((error) => error.code, 'code', NetworkImageErrorCode.httpStatus)
            .having((error) => error.statusCode, 'statusCode', 404),
      ),
    );
  });

  test('a 500 fails with its status', () async {
    // Arrange
    server.route(
      path: '/broken.png',
      route: (request) async {
        request.response.statusCode = 500;
        await request.response.close();
      },
    );

    // Act
    final fetching = fetch(path: '/broken.png');

    // Assert
    await expectLater(fetching, _failsWith(NetworkImageErrorCode.httpStatus));
  });

  test('a redirect is followed to the media', () async {
    // Arrange
    server
      ..route(
        path: '/old.png',
        route: (request) async {
          await request.response.redirect(server.url('/new.png'));
        },
      )
      ..serveBytes(path: '/new.png', bytes: Uint8List.fromList([1, 2, 3]));

    // Act
    final response = await fetch(path: '/old.png');

    // Assert
    expect(await _bodyOf(response), [1, 2, 3]);
    expect(server.countOf('/new.png'), 1);
  });

  test('a loop of redirects fails as a network failure', () async {
    // Arrange
    server.route(
      path: '/loop.png',
      route: (request) async {
        await request.response.redirect(server.url('/loop.png'));
      },
    );

    // Act
    final fetching = fetch(path: '/loop.png');

    // Assert
    await expectLater(fetching, _failsWith(NetworkImageErrorCode.network));
  });

  test('a 206 to a request for the whole media fails as incomplete', () async {
    // Arrange
    server.route(
      path: '/partial.png',
      route: (request) async {
        request.response
          ..statusCode = 206
          ..headers.set('content-range', 'bytes 0-1/10')
          ..add([1, 2]);
        await request.response.close();
      },
    );

    // Act
    final fetching = fetch(path: '/partial.png');

    // Assert
    await expectLater(fetching, _failsWith(NetworkImageErrorCode.incompleteResponse));
  });

  test('a body shorter than announced fails', () async {
    // Arrange
    server.route(
      path: '/short.png',
      route: (request) async {
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.write(
          'HTTP/1.1 200 OK\r\ncontent-length: 1000\r\ncontent-type: image/png\r\n\r\n'
          '0123456789',
        );
        await socket.flush();
        await socket.close();
      },
    );

    // Act
    final response = await fetch(path: '/short.png');

    // Assert
    await expectLater(_bodyOf(response), throwsA(isA<NetworkImageException>()));
  });

  test('a server that does not answer times out', () async {
    // Arrange
    server.route(
      path: '/slow.png',
      route: (request) async {
        await Future<void>.delayed(_timeout * 4);
        await request.response.close();
      },
    );

    // Act
    final fetching = fetch(path: '/slow.png');

    // Assert
    await expectLater(fetching, _failsWith(NetworkImageErrorCode.timeout));
  });

  test('a body that stops coming times out', () async {
    // Arrange
    server.route(
      path: '/stalled.png',
      route: (request) async {
        request.response
          ..contentLength = 10
          ..add([1, 2]);
        await request.response.flush();
        await Future<void>.delayed(_timeout * 4);
      },
    );

    // Act
    final response = await fetch(path: '/stalled.png');

    // Assert
    await expectLater(_bodyOf(response), _failsWith(NetworkImageErrorCode.timeout));
  });

  test('a revalidation answered 304 is not modified', () async {
    // Arrange
    server.route(
      path: '/same.png',
      route: (request) async {
        request.response.statusCode = request.headers.value('if-none-match') == '"v1"'
            ? HttpStatus.notModified
            : HttpStatus.ok;
        await request.response.close();
      },
    );

    // Act
    final response = await fetch(
      path: '/same.png',
      stale: const ImageVersion(etag: '"v1"', lastModified: 'Mon, 02 Nov 2026 10:00:00 GMT'),
    );

    // Assert
    expect(response, isA<ImageUnchanged>());
    expect(server.requests.single.headers['if-modified-since'], 'Mon, 02 Nov 2026 10:00:00 GMT');
  });

  test('a 304 to a request without validators fails with its status', () async {
    // Arrange
    server.route(
      path: '/odd.png',
      route: (request) async {
        request.response.statusCode = HttpStatus.notModified;
        await request.response.close();
      },
    );

    // Act
    final fetching = fetch(path: '/odd.png');

    // Assert
    await expectLater(fetching, _failsWith(NetworkImageErrorCode.httpStatus));
  });

  test('an abort stops the download as cancelled', () async {
    // Arrange
    server.route(
      path: '/endless.png',
      route: (request) async {
        await Future<void>.delayed(const Duration(seconds: 5));
      },
    );
    final abort = Completer<void>();

    // Act
    final fetching = downloader.send(query: WholeImageQuery(server.url('/endless.png')), abort: abort.future);
    abort.complete();

    // Assert
    await expectLater(fetching, _failsWith(NetworkImageErrorCode.cancelled));
  });

  test('a refused connection fails as a network failure', () async {
    // Arrange
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();

    // Act
    final fetching = downloader.send(
      query: WholeImageQuery(Uri.parse('http://127.0.0.1:$port/a.png')),
      abort: Completer<void>().future,
    );

    // Assert
    await expectLater(fetching, _failsWith(NetworkImageErrorCode.network));
  });
}
