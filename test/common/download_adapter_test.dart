import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio_http2_adapter/dio_http2_adapter.dart';
import 'package:fl_clash/common/download_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http2/http2.dart';

import '../helpers/h2_server.dart';

class _NoH2 implements ConnectionManager {
  @override
  Future<ClientTransportConnection> getConnection(
    RequestOptions options,
    List<RedirectRecord> redirects,
  ) => throw DioH2NotSupportedException(options.uri, 'http/1.1');

  @override
  void removeConnection(ClientTransportConnection transport) {}

  @override
  void close({bool force = false}) {}

  @override
  int get cachedConnectionsCount => 0;
}

class _Http1 implements HttpClientAdapter {
  final asked = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked.add(options.uri);
    return ResponseBody.fromString('proxies: []\n', 200);
  }

  @override
  void close({bool force = false}) {}
}

H2Pool _pool({bool cleartext = true}) => H2Pool(
  findProxy: (_) => 'DIRECT',
  allowBadCertificate: (_, _, _) => false,
  cleartext: cleartext,
);

Dio _dio({ConnectionManager? connectionManager, HttpClientAdapter? http1}) =>
    Dio()
      ..httpClientAdapter = DownloadAdapter(
        userAgent: () => 'FlClashX/test',
        findProxy: (_) => 'DIRECT',
        allowBadCertificate: (_, _, _) => false,
        http1: http1 ?? _Http1(),
        connectionManager: connectionManager ?? _pool(),
      );

void main() {
  group('proxyOf', () {
    test('reads the rule findProxy gives, credentials as written', () {
      expect(proxyOf('DIRECT'), isNull);
      expect(proxyOf('PROXY localhost:7890'), (
        host: 'localhost',
        port: 7890,
        credentials: null,
      ));
      expect(
        proxyOf('PROXY us@er:p@ss:w@localhost:7890')?.credentials,
        'us@er:p@ss:w',
      );
    });
  });

  group('over h2', () {
    late H2Server server;

    setUp(() async => server = await H2Server.start());
    tearDown(() => server.close());

    test('names the client and inflates a gzip body', () async {
      late Map<String, String> seen;
      server.handler = (headers, stream) {
        seen = headers;
        stream
          ..sendHeaders([
            Header.ascii(':status', '200'),
            Header.ascii('content-encoding', 'gzip'),
          ])
          ..sendData(
            gzip.encode(utf8.encode('proxies: []\n')),
            endStream: true,
          );
      };

      final response = await _dio().get<String>(
        server.url('sub'),
        options: Options(headers: {'x-device-model': 'Redmi Note 13 Pro+ 5G'}),
      );

      expect(response.data, 'proxies: []\n');
      expect(response.extra[HttpClientAdapter.extraKeyHttpVersion], '2.0');
      expect(response.headers.value('content-encoding'), isNull);
      expect(seen['user-agent'], 'FlClashX/test');
      expect(seen['accept-encoding'], 'gzip');
      expect(seen['x-device-model'], 'Redmi Note 13 Pro+ 5G');
    });

    test('fails a body that ends short of its length', () async {
      server.handler = (_, stream) {
        stream
          ..sendHeaders([
            Header.ascii(':status', '200'),
            Header.ascii('content-length', '100'),
          ])
          ..sendData(utf8.encode('proxies:'), endStream: true);
      };

      await expectLater(
        _dio().get<String>(server.url('sub')),
        throwsA(isA<DioException>()),
      );
    });

    test('fails a body longer than its length', () async {
      server.handler = (_, stream) {
        stream
          ..sendHeaders([
            Header.ascii(':status', '200'),
            Header.ascii('content-length', '4'),
          ])
          ..sendData(utf8.encode('proxies: []\n'), endStream: true);
      };

      await expectLater(
        _dio().get<String>(server.url('sub')),
        throwsA(isA<DioException>()),
      );
    });

    test('sends a header outside ASCII with the rest replaced', () async {
      late Map<String, String> seen;
      server.handler = (headers, stream) {
        seen = headers;
        stream.sendHeaders([Header.ascii(':status', '200')], endStream: true);
      };

      await _dio().get<String>(
        server.url('sub'),
        options: Options(headers: {'x-device-model': 'Телефон 9'}),
      );

      expect(seen['x-device-model'], '??????? 9');
    });

    test('joins a list header and leaves a null one out', () async {
      late Map<String, String> seen;
      server.handler = (headers, stream) {
        seen = headers;
        stream.sendHeaders([Header.ascii(':status', '200')], endStream: true);
      };

      await _dio().get<String>(
        server.url('sub'),
        options: Options(
          headers: {
            'x-hwid': null,
            'x-tags': ['a', 'b'],
          },
        ),
      );

      expect(seen['x-tags'], 'a, b');
      expect(seen.containsKey('x-hwid'), isFalse);
    });
  });

  test('a server without h2 is asked again over HTTP/1.1', () async {
    final http1 = _Http1();

    final response = await _dio(
      connectionManager: _NoH2(),
      http1: http1,
    ).get<String>('https://example.com/sub');

    expect(response.data, 'proxies: []\n');
    expect(http1.asked, [Uri.parse('https://example.com/sub')]);
  });

  test('plain http goes straight to HTTP/1.1', () async {
    final http1 = _Http1();

    await _dio(
      connectionManager: _pool(cleartext: false),
      http1: http1,
    ).get<String>('http://127.0.0.1:9/sub');

    expect(http1.asked, [Uri.parse('http://127.0.0.1:9/sub')]);
  });
}
