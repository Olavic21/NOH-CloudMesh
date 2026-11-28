import 'dart:async';
import 'dart:io';

import 'package:noh_server/src/dispatch/router.dart';
import 'package:noh_server/src/net/connection.dart';

/// Démarre le serveur TCP (boucle locale uniquement, comme prévu par le plan).
/// Chaque client est traité par une [ClientConnection].
Future<ServerSocket> startServer({
  required Router router,
  int port = 4000,
  int maxFrameLength = 1048576,
}) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);

  server.listen((Socket socket) {
    final remote = '${socket.remoteAddress.address}:${socket.remotePort}';
    stdout.writeln('Client connecté : $remote');

    final connection = ClientConnection(
      socket,
      router,
      maxFrameLength: maxFrameLength,
    );
    unawaited(
      connection
          .run()
          .then((_) => stdout.writeln('Client déconnecté : $remote')),
    );
  });

  return server;
}
