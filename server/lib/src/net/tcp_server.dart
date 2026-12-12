/// Serveur TCP principal pour N.O.H. CloudMesh.
library;

import 'dart:convert';
import 'dart:io';

import 'package:noh_common/framing.dart';
import 'package:noh_common/protocol.dart';
import '../../database/database.dart';
import 'client_registry.dart';
import 'protocol_processor.dart';

/// Serveur TCP qui traite les requêtes clients avec Length-Prefix Framing.
class TcpServer {
  TcpServer({required this.port});

  final int port;
  ServerSocket? _server;
  final ProtocolProcessor _processor = ProtocolProcessor();

  /// Démarre le serveur TCP.
  Future<void> start() async {
    // Connecter à la base de données PostgreSQL
    await DatabaseService.instance.connect();

    // Lier le serveur sur le port spécifié
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    print('TCP server listening on port $port');

    // Écouter les connexions entrantes
    _server!.listen(_handleClient);
  }

  /// Arrête le serveur.
  Future<void> stop() async {
    await _server?.close();
    await DatabaseService.instance.close();
    print('TCP server stopped');
  }

  /// Gère une connexion client.
  void _handleClient(Socket socket) {
    final remote = '${socket.remoteAddress.address}:${socket.remotePort}';
    print('TCP client connected: $remote');

    // Créer un framer spécifique à cette connexion
    final clientFramer = LengthPrefixFramer();

    // Enregistrer la connexion pour les événements temps réel
    final connection = ClientRegistry.instance.register(
      (json) => socket.add(encodeFrame(utf8.encode(json))),
    );

    socket.listen(
      (List<int> data) {
        try {
          // Ajouter les données au framer
          final messages = clientFramer.add(data);

          // Traiter chaque message complet
          for (final message in messages) {
            _handleMessage(socket, message, connection);
          }
        } on FrameTooLargeException catch (e) {
          print('Frame too large from $remote: $e');
          socket.close();
        } catch (e) {
          print('Framing error from $remote: $e');
          socket.close();
        }
      },
      onError: (Object error) {
        print('Error on $remote: $error');
        socket.close();
      },
      onDone: () {
        print('TCP client disconnected: $remote');
        ClientRegistry.instance.remove(connection.id);
        socket.close();
      },
    );
  }

  /// Traite un message reçu d'un client.
  Future<void> _handleMessage(
    Socket socket,
    List<int> messageBytes,
    ClientConnection connection,
  ) async {
    final response = await _processor.processMessage(
      messageBytes,
      connection: connection,
    );
    _sendResponse(socket, response);
  }

  /// Envoie une réponse au client.
  void _sendResponse(Socket socket, Response response) {
    final json = jsonEncode(response.toJson());
    final body = utf8.encode(json);
    final frame = encodeFrame(body);

    socket.add(frame);
    print('Sent: $json');
  }
}
