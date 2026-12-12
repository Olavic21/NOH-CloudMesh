/// Traitement partagé des messages du protocole N.O.H. CloudMesh.
///
/// Utilisé par le serveur TCP (Length-Prefix Framing) et le serveur
/// WebSocket : les deux transportent les mêmes messages JSON.
library;

import 'dart:convert';

import 'package:noh_common/protocol.dart';
import '../../auth/login_handler.dart';
import '../../auth/logout_handler.dart';
import '../../auth/profile_handler.dart';
import '../../auth/user_management_handler.dart';
import '../../notifications/notification_handler.dart';
import '../../requests/request_handler.dart';
import 'client_registry.dart';

/// Décode une requête JSON et produit la réponse correspondante.
class ProtocolProcessor {
  ProtocolProcessor();

  final LoginHandler _loginHandler = LoginHandler.instance;
  final LogoutHandler _logoutHandler = LogoutHandler.instance;
  final ProfileHandler _profileHandler = ProfileHandler.instance;
  final UserManagementHandler _userManagementHandler =
      UserManagementHandler.instance;
  final RequestHandler _requestHandler = RequestHandler.instance;
  final NotificationHandler _notificationHandler =
      NotificationHandler.instance;

  /// Traite un message brut (octets JSON) et retourne la réponse.
  ///
  /// Ne lève jamais d'exception : les erreurs sont converties en
  /// [Response] de statut erreur.
  ///
  /// [connection] identifie la connexion cliente : elle est associée à
  /// l'utilisateur après un LOGIN réussi pour permettre les événements
  /// temps réel.
  Future<Response> processMessage(
    List<int> messageBytes, {
    ClientConnection? connection,
  }) async {
    String? requestId;
    try {
      final jsonString = utf8.decode(messageBytes);
      final json = jsonDecode(jsonString) as Map<String, dynamic>;

      print('Received: $jsonString');

      requestId = json['request_id'] as String?;
      final request = Request.fromJson(json);

      final response = await _routeRequest(request);

      // Associer/dissocier la connexion selon l'action
      if (connection != null) {
        if (request.action == RequestAction.login &&
            response.status == ResponseStatus.success) {
          final userId = response.data?['user']?['id'];
          if (userId is int) {
            ClientRegistry.instance.bindUser(connection.id, userId);
          }
        } else if (request.action == RequestAction.logout) {
          ClientRegistry.instance.unbindUser(connection.id);
        }
      }

      return response;
    } catch (e, stackTrace) {
      print('Error handling message: $e');
      print('StackTrace: $stackTrace');
      return Response.error(
        requestId ?? 'error-${DateTime.now().millisecondsSinceEpoch}',
        'Invalid request format: $e',
      );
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
      case RequestAction.getServices:
      case RequestAction.updateService:
      case RequestAction.submitRequest:
      case RequestAction.getMyRequests:
      case RequestAction.getServiceRequests:
      case RequestAction.getRequestDetails:
      case RequestAction.updateRequestStatus:
      case RequestAction.uploadAttachment:
      case RequestAction.downloadAttachment:
        return await _requestHandler.handle(request);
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
}
