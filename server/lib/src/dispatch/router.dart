import 'dart:io';

import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/protocol/request.dart';
import 'package:noh_server/src/protocol/response.dart';
import 'package:noh_server/src/services/service_exception.dart';

/// Traite une requête valide et renvoie le payload de la réponse.
typedef Handler = Future<Map<String, Object?>> Function(Request request);

/// Associe chaque type de requête à son handler.
class Router {
  final Map<String, Handler> _handlers = {};

  void register(String type, Handler handler) {
    _handlers[type] = handler;
  }

  /// Renvoie la ligne de réponse, sans LF final.
  /// Une ServiceException est renvoyée telle quelle ; toute autre exception
  /// devient INTERNE, sans détail technique pour le client.
  Future<String> dispatch(Request request) async {
    final handler = _handlers[request.type];
    if (handler == null) {
      return encodeError(
        id: request.id,
        code: ErrorCode.unknownType,
        message: 'Action non reconnue',
      );
    }

    try {
      final payload = await handler(request);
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
}
