import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http2/http2.dart';

typedef H2Handler =
    FutureOr<void> Function(
      Map<String, String> headers,
      ServerTransportStream stream,
    );

/// An h2c server on loopback: the download adapter speaks HTTP/2 with prior
/// knowledge to an http:// URL, so tests need no certificate.
class H2Server {
  H2Server._(this._socket);

  final ServerSocket _socket;
  final _connections = <ServerTransportConnection>[];
  H2Handler handler = (_, stream) =>
      stream.sendHeaders([Header.ascii(':status', '200')], endStream: true);

  static Future<H2Server> start() async {
    final server = H2Server._(
      await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    );
    server._socket.listen(server._accept);
    return server;
  }

  String url(String path) => 'http://127.0.0.1:${_socket.port}/$path';

  void _accept(Socket socket) {
    final connection = ServerTransportConnection.viaSocket(socket);
    _connections.add(connection);
    connection.incomingStreams.listen((stream) async {
      final headers = <String, String>{};
      await for (final message in stream.incomingMessages) {
        if (message is HeadersStreamMessage) {
          for (final header in message.headers) {
            headers[utf8.decode(header.name)] = utf8.decode(header.value);
          }
        }
      }
      await handler(headers, stream);
    });
  }

  Future<void> close() async {
    for (final connection in _connections) {
      await connection.terminate();
    }
    await _socket.close();
  }
}
