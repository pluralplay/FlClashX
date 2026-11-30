import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio_http2_adapter/dio_http2_adapter.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http2/http2.dart';

typedef BadCertificatePolicy =
    bool Function(X509Certificate certificate, String host, int port);

typedef ProxyAddress = ({String host, int port, String? credentials});

const _connectTimeout = Duration(seconds: 15);
const _idleTimeout = Duration(seconds: 15);

/// HTTP/2 first, else [http1], with FlClashHttpOverrides' proxy and certificates.
class DownloadAdapter implements HttpClientAdapter {
  DownloadAdapter({
    required String Function() userAgent,
    required String Function(Uri url) findProxy,
    required BadCertificatePolicy allowBadCertificate,
    required HttpClientAdapter http1,
    @visibleForTesting ConnectionManager? connectionManager,
  }) : _http1 = http1,
       _h2 = Http2Adapter(
         connectionManager ??
             H2Pool(
               findProxy: findProxy,
               allowBadCertificate: allowBadCertificate,
             ),
         onNotSupported: (_, _, _, notSupported) async => throw notSupported,
       ),
       _userAgent = userAgent;

  final Http2Adapter _h2;
  final HttpClientAdapter _http1;
  final String Function() _userAgent;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    options.headers = {
      HttpHeaders.userAgentHeader: _userAgent(),
      HttpHeaders.acceptEncodingHeader: 'gzip',
      for (final MapEntry(:key, :value) in options.headers.entries)
        if (value != null)
          key: _ascii(value is List ? value.join(', ') : '$value'),
    };
    final receiveErrors = options.receiveDataWhenStatusError;
    // Otherwise the h2 adapter buffers redirect and error bodies nobody reads.
    options.receiveDataWhenStatusError = false;
    var cancelled = false;
    unawaited(cancelFuture?.whenComplete(() => cancelled = true));
    final ResponseBody body;
    try {
      body = await _h2.fetch(options, requestStream, cancelFuture);
    } on DioH2NotSupportedException {
      if (cancelled) rethrow;
      options.receiveDataWhenStatusError = receiveErrors;
      return _http1.fetch(options, requestStream, cancelFuture);
    }
    // The h2 adapter ignores cancelFuture for a GET; dio has given up on it.
    // ignore: invalid_use_of_internal_member
    if (cancelled) body.close();
    _checkLength(body);
    _gunzip(body);
    return body;
  }

  @override
  void close({bool force = false}) {
    _h2.close(force: force);
    _http1.close(force: force);
  }
}

/// HPACK headers go out as ASCII, and the adapter throws on anything else.
String _ascii(String value) =>
    String.fromCharCodes(value.runes.map((rune) => rune < 0x80 ? rune : 0x3F));

/// dart:io holds a body to its Content-Length; h2 leaves that to the client.
void _checkLength(ResponseBody body) {
  final values = body.headers[HttpHeaders.contentLengthHeader];
  if (values == null || values.isEmpty) return;
  final lengths = {for (final value in values) int.tryParse(value.trim())};
  final declared = lengths.length == 1 ? lengths.single : null;
  var received = 0;
  var failed = false;
  void fail(EventSink<Uint8List> sink, String message) {
    failed = true;
    sink
      ..addError(HttpException(message))
      ..close();
  }

  body.stream = body.stream.transform(
    StreamTransformer.fromHandlers(
      handleData: (chunk, sink) {
        if (failed) return;
        received += chunk.length;
        if (declared == null || received > declared) {
          return fail(sink, 'Content-Length does not match the body');
        }
        sink.add(chunk);
      },
      handleDone: (sink) {
        if (failed) return;
        if (declared == null || received < declared) {
          return fail(sink, 'Connection closed while receiving data');
        }
        sink.close();
      },
    ),
  );
}

void _gunzip(ResponseBody body) {
  final encoding = body.headers[HttpHeaders.contentEncodingHeader];
  if (encoding == null ||
      encoding.length != 1 ||
      encoding.single.trim().toLowerCase() != 'gzip') {
    return;
  }
  body.headers
    ..remove(HttpHeaders.contentEncodingHeader)
    ..remove(HttpHeaders.contentLengthHeader);
  body.stream = body.stream
      .cast<List<int>>()
      .transform(gzip.decoder)
      .map((chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk));
}

/// Pools connections per proxy rule as well as per origin, so a Core that
/// starts or stops takes the next download with it.
@visibleForTesting
class H2Pool implements ConnectionManager {
  H2Pool({
    required this.findProxy,
    required this.allowBadCertificate,
    @visibleForTesting this.cleartext = false,
  });

  final String Function(Uri url) findProxy;
  final BadCertificatePolicy allowBadCertificate;
  final bool cleartext;
  final _open = <String, ClientTransportConnection>{};
  final _pending = <String, Future<ClientTransportConnection>>{};
  bool _closed = false;

  @override
  Future<ClientTransportConnection> getConnection(
    RequestOptions options,
    List<RedirectRecord> redirects,
  ) {
    if (_closed) throw StateError('the download pool is closed');
    final uri = redirects.isEmpty
        ? options.uri
        : Http2Adapter.resolveRedirectUri(options.uri, redirects.last.location);
    final rule = findProxy(uri);
    final key = '$rule ${uri.scheme}://${uri.host}:${uri.port}';
    final open = _open[key];
    if (open != null && open.isOpen) return Future.value(open);
    return _pending[key] ??= _connect(uri, proxyOf(rule))
        .then((transport) => _keep(key, transport))
        .whenComplete(() {
          _pending.remove(key);
        });
  }

  ClientTransportConnection _keep(
    String key,
    ClientTransportConnection transport,
  ) {
    if (_closed) {
      transport.terminate().ignore();
      throw StateError('the download pool is closed');
    }
    _open[key] = transport;
    Timer? idle;
    transport.onActiveStateChanged = (active) {
      idle?.cancel();
      if (active) return;
      idle = Timer(_idleTimeout, () {
        if (_open[key] == transport) _open.remove(key);
        transport.finish().ignore();
      });
    };
    return transport;
  }

  Future<ClientTransportConnection> _connect(
    Uri uri,
    ProxyAddress? proxy,
  ) async {
    final secure = uri.scheme == 'https';
    if (!secure && (proxy != null || !cleartext)) {
      throw DioH2NotSupportedException(uri, null);
    }
    final Socket socket;
    if (proxy != null) {
      socket = await _tunnel(proxy, uri);
    } else {
      final plain = await Socket.connect(
        uri.host,
        uri.port,
        timeout: _connectTimeout,
      );
      socket = secure ? await _secure(plain, uri) : plain;
    }
    final protocol = socket is SecureSocket ? socket.selectedProtocol : 'h2';
    if (protocol != 'h2') {
      socket.destroy();
      throw DioH2NotSupportedException(uri, protocol);
    }
    return ClientTransportConnection.viaSocket(socket);
  }

  /// The handshake owns the socket, so one finishing after the timeout dies there.
  Future<SecureSocket> _secure(Socket socket, Uri uri) {
    final handshake =
        SecureSocket.secure(
          socket,
          host: uri.host,
          supportedProtocols: const ['h2', 'http/1.1'],
          onBadCertificate: (certificate) =>
              allowBadCertificate(certificate, uri.host, uri.port),
        ).onError<HandshakeException>(
          (_, _) => throw DioH2NotSupportedException(uri, null),
          test: (error) =>
              error.osError?.message.contains('NO_APPLICATION_PROTOCOL') ??
              false,
        );
    return handshake.timeout(
      _connectTimeout,
      onTimeout: () {
        handshake
            .then((secured) => secured.destroy(), onError: (_) {})
            .ignore();
        throw const SocketException('TLS handshake timed out');
      },
    );
  }

  /// The reply subscription stays attached until SecureSocket.secure has the
  /// socket, the order dio_http2_adapter's own tunnel uses.
  Future<SecureSocket> _tunnel(ProxyAddress proxy, Uri target) async {
    final socket = await Socket.connect(
      proxy.host,
      proxy.port,
      timeout: _connectTimeout,
    );
    final authority = '${target.host}:${target.port}';
    final credentials = proxy.credentials;
    socket.write(
      'CONNECT $authority HTTP/1.1\r\nHost: $authority\r\n'
      '${credentials == null ? '' : 'Proxy-Authorization: Basic ${base64Encode(utf8.encode(credentials))}\r\n'}'
      '\r\n',
    );
    final reply = <int>[];
    final established = Completer<void>();
    void fail(Object error) {
      if (!established.isCompleted) established.completeError(error);
    }

    final subscription = socket.listen(
      (data) {
        if (established.isCompleted) return;
        reply.addAll(data);
        final text = latin1.decode(reply);
        if (!text.contains('\r\n\r\n')) return;
        final status = text.substring(0, text.indexOf('\r\n'));
        if (RegExp(r'^HTTP/1\.[01] 200\b').hasMatch(status)) {
          established.complete();
        } else {
          fail(SocketException('Proxy refused the tunnel: $status'));
        }
      },
      onError: fail,
      onDone: () => fail(const SocketException('Proxy closed the tunnel')),
    );
    try {
      await established.future.timeout(
        _connectTimeout,
        onTimeout: () => throw const SocketException('Proxy tunnel timed out'),
      );
      return await _secure(socket, target);
    } catch (_) {
      socket.destroy();
      rethrow;
    } finally {
      unawaited(subscription.cancel());
    }
  }

  @override
  void removeConnection(ClientTransportConnection transport) {
    _open.removeWhere((_, open) => open == transport);
    transport.finish().ignore();
  }

  @override
  void close({bool force = false}) {
    _closed = true;
    for (final transport in _open.values) {
      (force ? transport.terminate() : transport.finish()).ignore();
    }
    _open.clear();
  }

  @override
  int get cachedConnectionsCount => _open.length;
}

/// The `PROXY [user:password@]host:port` rule findProxy gives; null for
/// DIRECT. Credentials stay as written, the way dart:io sends them.
@visibleForTesting
ProxyAddress? proxyOf(String rule) {
  final trimmed = rule.trim();
  if (!trimmed.startsWith('PROXY ')) return null;
  final address = trimmed.substring('PROXY '.length).trim();
  final at = address.lastIndexOf('@');
  final hostPort = address.substring(at + 1);
  final colon = hostPort.lastIndexOf(':');
  return (
    host: hostPort.substring(0, colon),
    port: int.parse(hostPort.substring(colon + 1)),
    credentials: at < 0 ? null : address.substring(0, at),
  );
}
