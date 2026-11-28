import 'dart:io';

import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/auth/authenticator.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/protocol/request.dart';
import 'package:noh_server/src/protocol/response.dart';
import 'package:noh_server/src/services/service_exception.dart';

/// Handler d'une action ouverte, sans authentification.
typedef Handler = Future<Map<String, Object?>> Function(Request request);

/// Handler d'une action protégée : reçoit l'utilisateur déjà authentifié.
typedef AuthHandler = Future<Map<String, Object?>> Function(
  Request request,
  AuthUser user,
);

final class _Route {
  _Route.open(this.handler) : authHandler = null;
  _Route.authenticated(this.authHandler) : handler = null;

  final Handler? handler;
  final AuthHandler? authHandler;
}

/// Associe chaque type de requête à son handler et vérifie le jeton si besoin.
class Router {
  Router({Authenticator? authenticator}) : _authenticator = authenticator;

  final Authenticator? _authenticator;
  final Map<String, _Route> _routes = {};

  void register(String type, Handler handler) {
    _routes[type] = _Route.open(handler);
  }

  void registerAuthenticated(String type, AuthHandler handler) {
    _routes[type] = _Route.authenticated(handler);
  }

  /// Renvoie la ligne de réponse, sans LF final.
  /// Une exception inattendue ne fuit jamais vers le client.
  Future<String> dispatch(Request request) async {
    final route = _routes[request.type];
    if (route == null) {
      return encodeError(
        id: request.id,
        code: ErrorCode.unknownType,
        message: 'Action non reconnue',
      );
    }

    try {
      final Map<String, Object?> payload;
      if (route.authHandler == null) {
        payload = await route.handler!(request);
      } else {
        final user = await _authenticate(request.token);
        payload = await route.authHandler!(request, user);
      }
      return encodeOk(id: request.id, payload: payload);
    } on ServiceException catch (error) {
      return encodeError(
        id: request.id,
        code: error.code,
        message: error.message,
      );
    } catch (error, stack) {
      stderr.writeln('Erreur interne (${request.type}) : $error\n$stack');
      return encodeError(
        id: request.id,
        code: ErrorCode.internal,
        message: 'Erreur serveur, réessayez plus tard',
      );
    }
  }

  Future<AuthUser> _authenticate(String? token) async {
    if (token == null || token.isEmpty) {
      throw ServiceException(
        ErrorCode.authRequired,
        'Authentification requise',
      );
    }

    final authenticator = _authenticator;
    if (authenticator == null) {
      throw StateError('Aucun authentificateur configuré');
    }

    final user = await authenticator.userForToken(token);
    if (user == null) {
      throw ServiceException(
        ErrorCode.authInvalid,
        'Session invalide ou expirée',
      );
    }
    return user;
  }
}
