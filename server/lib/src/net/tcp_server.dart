/// Serveur TCP principal pour N.O.H. CloudMesh.
library;

import 'dart:convert';
import 'dart:io';

import 'package:noh_common/framing.dart';
import 'package:noh_common/protocol.dart';
import '../../auth/login_handler.dart';
import '../../auth/logout_handler.dart';
import '../../auth/profile_handler.dart';
import '../../auth/user_management_handler.dart';
import '../../database/database.dart';
import '../../notifications/notification_handler.dart';

/// Serveur TCP qui traite les requêtes clients avec Length-Prefix Framing.
class TcpServer {
  TcpServer({required this.port});

  final int port;
  ServerSocket? _server;
  final LoginHandler _loginHandler = LoginHandler.instance;
  final LogoutHandler _logoutHandler = LogoutHandler.instance;
  final ProfileHandler _profileHandler = ProfileHandler.instance;
  final UserManagementHandler _userManagementHandler =
      UserManagementHandler.instance;
  final NotificationHandler _notificationHandler = NotificationHandler.instance;

  /// Démarre le serveur TCP.
  Future<void> start() async {
    // Connecter à la base de données PostgreSQL
    await DatabaseService.instance.connect();

    // Lier le serveur sur le port spécifié
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    print('Server listening on port $port');

    // Écouter les connexions entrantes
    _server!.listen(_handleClient);
  }

  /// Arrête le serveur.
  Future<void> stop() async {
    await _server?.close();
    await DatabaseService.instance.close();
    print('Server stopped');
  }

  /// Gère une connexion client.
  void _handleClient(Socket socket) {
    final remote = '${socket.remoteAddress.address}:${socket.remotePort}';
    print('Client connected: $remote');

    // Créer un framer spécifique à cette connexion
    final clientFramer = LengthPrefixFramer();

    socket.listen(
      (List<int> data) {
        try {
          // Ajouter les données au framer
          final messages = clientFramer.add(data);

          // Traiter chaque message complet
          for (final message in messages) {
            _handleMessage(socket, message);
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
        print('Client disconnected: $remote');
        socket.close();
      },
    );
  }

  /// Traite un message reçu d'un client.
  Future<void> _handleMessage(Socket socket, List<int> messageBytes) async {
    String? requestId;
    try {
      // Décoder le message JSON
      final jsonString = utf8.decode(messageBytes);
      final json = jsonDecode(jsonString) as Map<String, dynamic>;

      print('Received: $jsonString');

      // Extraire le request_id tôt pour les réponses d'erreur
      requestId = json['request_id'] as String?;

      // Parser la requête
      final request = Request.fromJson(json);

      // Router vers le handler approprié
      final response = await _routeRequest(request);

      // Envoyer la réponse
      _sendResponse(socket, response);
    } catch (e, stackTrace) {
      print('Error handling message: $e');
      print('StackTrace: $stackTrace');
      final errorResponse = Response.error(
        requestId ?? 'error-${DateTime.now().millisecondsSinceEpoch}',
        'Invalid request format: $e',
      );
      _sendResponse(socket, errorResponse);
    }
  }

  /// Route la requête vers le handler approprié.
  Future<Response> _routeRequest(Request request) async {
    switch (request.action) {
      case RequestAction.login:
        return await _loginHandler.handle(request);
      case RequestAction.logout:
        return await _logoutHandler.handle(request);
      case RequestAction.getProfile:
      case RequestAction.updateProfile:
        return await _profileHandler.handle(request);
      case RequestAction.listUsers:
      case RequestAction.createUser:
      case RequestAction.updateUser:
      case RequestAction.deleteUser:
        return await _userManagementHandler.handle(request);
      case RequestAction.getNotifications:
      case RequestAction.acknowledgeNotification:
        return await _notificationHandler.handle(request);
      default:
        return Response.error(
          request.requestId,
          'Action not implemented: ${request.action.value}',
        );
    }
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
