/// Client WebSocket pour communiquer avec le serveur N.O.H. CloudMesh.
///
/// Fonctionne sur toutes les plateformes Flutter, y compris le web
/// (les navigateurs ne supportent pas les sockets TCP brutes).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:noh_common/protocol.dart';
import 'package:web_socket_channel/status.dart' as ws_status;
import 'package:web_socket_channel/web_socket_channel.dart';

/// Client de transport WebSocket vers le serveur.
class ServerClient {
  ServerClient({required this.host, required this.port});

  final String host;
  final int port;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  final StreamController<Response> _responseController =
      StreamController.broadcast();
  final StreamController<Event> _eventController =
      StreamController.broadcast();

  /// État de connexion.
  bool get isConnected => _channel != null;

  /// Stream des réponses du serveur.
  Stream<Response> get responseStream => _responseController.stream;

  /// Stream des événements du serveur.
  Stream<Event> get eventStream => _eventController.stream;

  /// Connecte au serveur WebSocket.
  Future<void> connect() async {
    if (isConnected) {
      return;
    }

    final uri = Uri(scheme: 'ws', host: host, port: port, path: '/');
    _channel = WebSocketChannel.connect(uri);
    developer.log('Connecting to server at ws://$host:$port');

    _subscription = _channel!.stream.listen(
      _handleData,
      onError: _handleError,
      onDone: _handleDone,
    );
  }

  /// Déconnecte du serveur.
  void disconnect() {
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close(ws_status.normalClosure);
    _channel = null;
    developer.log('Disconnected from server');
  }

  /// Envoie une requête au serveur et retourne la réponse.
  ///
  /// Cette méthode attend la réponse correspondant à la requête.
  Future<Response> sendRequest(Request request) async {
    if (!isConnected) {
      throw StateError('Not connected to server');
    }

    _sendJson(request.toJson());

    return await responseStream
        .firstWhere((r) => r.requestId == request.requestId);
  }

  /// Envoie une requête sans attendre la réponse (fire and forget).
  void sendRequestAsync(Request request) {
    if (!isConnected) {
      throw StateError('Not connected to server');
    }
    _sendJson(request.toJson());
  }

  /// Gère les données reçues du serveur.
  void _handleData(dynamic data) {
    // Le serveur envoie des messages texte JSON complets
    if (data is! String) {
      return;
    }

    try {
      final jsonString = data;
      final json = jsonDecode(jsonString) as Map<String, dynamic>;

      developer.log('Received: $jsonString');

      final type = json['type'] as String?;

      if (type == MessageType.response.value) {
        _responseController.add(Response.fromJson(json));
      } else if (type == MessageType.event.value) {
        _eventController.add(Event.fromJson(json));
      } else {
        developer.log('Unknown message type: $type');
      }
    } catch (e) {
      developer.log('Error handling message: $e');
    }
  }

  /// Envoie un message JSON au serveur.
  void _sendJson(Map<String, dynamic> json) {
    final jsonString = jsonEncode(json);
    _channel!.sink.add(jsonString);
    developer.log('Sent: $jsonString');
  }

  /// Gère les erreurs de connexion.
  void _handleError(Object error) {
    developer.log('WebSocket error: $error');
    disconnect();
  }

  /// Gère la fermeture de la connexion.
  void _handleDone() {
    developer.log('Connection closed by server');
    disconnect();
  }

  /// Libère les ressources.
  void dispose() {
    disconnect();
    _responseController.close();
    _eventController.close();
  }
}
