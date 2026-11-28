import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:noh_server/src/dispatch/routes.dart';
import 'package:noh_server/src/net/server.dart';
import 'package:test/test.dart';

StreamIterator<String> linesOf(Socket socket) {
  final lines = utf8.decoder.bind(socket).transform(const LineSplitter());
  return StreamIterator(lines);
}

Future<Map<String, dynamic>> nextResponse(StreamIterator<String> lines) async {
  expect(await lines.moveNext(), isTrue, reason: 'connexion fermée trop tôt');
  return jsonDecode(lines.current) as Map<String, dynamic>;
}

void main() {
  late ServerSocket server;

  tearDown(() async {
    await server.close();
  });

  test('deux requêtes dans un même paquet donnent deux réponses, dans l\'ordre',
      () async {
    server = await startServer(router: buildRouter(), port: 0);
    final socket = await Socket.connect('127.0.0.1', server.port);
    final lines = linesOf(socket);

    socket.add(utf8.encode(
      '{"id":1,"type":"echo","payload":{"n":1}}\n'
      '{"id":2,"type":"echo","payload":{"n":2}}\n',
    ));

    expect((await nextResponse(lines))['id'], equals(1));
    expect((await nextResponse(lines))['id'], equals(2));
    await socket.close();
  });

  test('une requête coupée en deux paquets est reconstruite', () async {
    server = await startServer(router: buildRouter(), port: 0);
    final socket = await Socket.connect('127.0.0.1', server.port);
    final lines = linesOf(socket);
    final bytes = utf8.encode('{"id":3,"type":"echo","payload":{"x":"abc"}}\n');

    socket.add(bytes.sublist(0, 10));
    await socket.flush();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    socket.add(bytes.sublist(10));

    expect((await nextResponse(lines))['id'], equals(3));
    await socket.close();
  });

  test('un JSON invalide ne ferme pas la connexion', () async {
    server = await startServer(router: buildRouter(), port: 0);
    final socket = await Socket.connect('127.0.0.1', server.port);
    final lines = linesOf(socket);

    socket.add(utf8.encode('{pas du json}\n{"id":4,"type":"echo"}\n'));

    final bad = await nextResponse(lines);
    expect(bad['id'], isNull);
    expect((bad['error'] as Map)['code'], equals('BAD_REQUEST'));

    expect((await nextResponse(lines))['id'], equals(4));
    await socket.close();
  });

  test('une ligne au-delà de la limite renvoie FRAME_TOO_LARGE puis ferme',
      () async {
    server =
        await startServer(router: buildRouter(), port: 0, maxFrameLength: 16);
    final socket = await Socket.connect('127.0.0.1', server.port);
    final lines = linesOf(socket);

    socket.add(utf8.encode('${'x' * 17}\n'));

    final error = await nextResponse(lines);
    expect((error['error'] as Map)['code'], equals('FRAME_TOO_LARGE'));
    expect(await lines.moveNext(), isFalse,
        reason: 'la connexion doit être fermée');
    await socket.close();
  });
}
