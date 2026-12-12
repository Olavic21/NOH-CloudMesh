/// Serveur WebSocket pour N.O.H. CloudMesh.
///
/// Expose le même protocole JSON que le serveur TCP, mais transporte
/// chaque message comme une trame WebSocket (pas de Length-Prefix
/// nécessaire : les messages WebSocket ont des frontières natives).
library;

import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf_io.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../database/database.dart';
import 'client_registry.dart';
import 'protocol_processor.dart';

/// Serveur WebSocket écoutant sur [port].
class WsServer {
  WsServer({required this.port});

  final int port;
  HttpServer? _server;
  final ProtocolProcessor _processor = ProtocolProcessor();

  /// Démarre le serveur WebSocket.
  Future<void> start() async {
    // Connecter à la base de données PostgreSQL
    await DatabaseService.instance.connect();

    final handler = webSocketHandler(
      (channel, subprotocol) => _handleConnection(channel),
    );

    _server = await serve(
      handler,
      InternetAddress.anyIPv4,
      port,
    );
    print('WebSocket server listening on port $port');
  }

  /// Arrête le serveur.
  Future<void> stop() async {
    await _server?.close(force: true);
    await DatabaseService.instance.close();
    print('WebSocket server stopped');
  }

  /// Gère une connexion WebSocket.
  void _handleConnection(WebSocketChannel channel) {
    print('WebSocket client connected');

    // Enregistrer la connexion pour les événements temps réel
    final connection = ClientRegistry.instance.register(
      (json) => channel.sink.add(json),
    );

    channel.stream.listen(
      (data) async {
        if (data is! String) {
          print('Ignoring non-text WebSocket message');
          return;
        }
        try {
          final response = await _processor.processMessage(
            utf8.encode(data),
            connection: connection,
          );
          final json = jsonEncode(response.toJson());
          channel.sink.add(json);
          print('WS sent: $json');
        } catch (e) {
          print('WS send error: $e');
        }
      },
      onError: (Object error) {
        print('WebSocket error: $error');
        ClientRegistry.instance.remove(connection.id);
        channel.sink.close();
      },
      onDone: () {
        print('WebSocket client disconnected');
        ClientRegistry.instance.remove(connection.id);
        channel.sink.close();
      },
    );
  }
}
