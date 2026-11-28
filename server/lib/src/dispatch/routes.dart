import 'package:noh_server/src/auth/auth_handlers.dart';
import 'package:noh_server/src/auth/authenticator.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/dispatch/router.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/services/request_attachments.dart';
import 'package:noh_server/src/services/request_history.dart';
import 'package:noh_server/src/services/request_queries.dart';
import 'package:noh_server/src/services/request_service.dart';
import 'package:noh_server/src/services/request_status_service.dart';
import 'package:noh_server/src/services/service_exception.dart';

/// Table des actions du serveur. Chaque module ajoute ses routes ici.
///
/// auth.* est enregistré dès qu'une base est fournie.
/// requests.* exige aussi un authentificateur.
Router buildRouter({Authenticator? authenticator, Database? database}) {
  final router = Router(authenticator: authenticator);
  router.register('echo', (request) async => request.payload);

  if (database != null) {
    _registerAuth(router, database);
  }
  if (authenticator != null && database != null) {
    _registerRequests(router, database);
  }
  return router;
}

void _registerAuth(Router router, Database db) {
  final auth = AuthHandlers(db);

  router.register('auth.login', (request) async {
    return auth.login(
      _requiredString(request.payload, 'username'),
      _requiredString(request.payload, 'password'),
    );
  });

  router.register('auth.logout', (request) async {
    final token = request.token;
    if (token == null || token.isEmpty) {
      throw ServiceException(
        ErrorCode.authRequired,
        'Authentification requise',
      );
    }
    await auth.logout(token);
    return <String, Object?>{};
  });

  router.registerAuthenticated('auth.me', (request, user) async {
    return {'user': await auth.me(user)};
  });
}

void _registerRequests(Router router, Database db) {
  final requests = RequestService(db);
  final queries = RequestQueries(db);
  final statuses = RequestStatusService(db);
  final history = RequestHistory(db, queries);
  final attachments = RequestAttachments(db, queries);

  router.registerAuthenticated('requests.create', (request, user) async {
    final created = await requests.create(
      actor: user,
      requestType: _requiredString(request.payload, 'request_type'),
      description: _requiredString(request.payload, 'description'),
    );
    return created.toPayload();
  });

  router.registerAuthenticated('requests.list_mine', (request, user) async {
    final items = await queries.listMine(
      user,
      limit:
          _optionalInt(request.payload, 'limit') ?? RequestQueries.defaultLimit,
      offset: _optionalInt(request.payload, 'offset') ?? 0,
    );
    return {'requests': items};
  });

  router.registerAuthenticated('requests.list_service', (request, user) async {
    final items = await queries.listService(
      user,
      status: _optionalString(request.payload, 'status'),
      limit:
          _optionalInt(request.payload, 'limit') ?? RequestQueries.defaultLimit,
      offset: _optionalInt(request.payload, 'offset') ?? 0,
    );
    return {'requests': items};
  });

  router.registerAuthenticated('requests.get', (request, user) async {
    final id = _requiredInt(request.payload, 'id');
    return {'request': await queries.get(user, id)};
  });

  router.registerAuthenticated('requests.transition', (request, user) async {
    return statuses.transition(
      actor: user,
      requestId: _requiredInt(request.payload, 'id'),
      toStatus: _requiredString(request.payload, 'to_status'),
      comment: _optionalString(request.payload, 'comment'),
    );
  });

  router.registerAuthenticated('requests.respond', (request, user) async {
    return statuses.respond(
      actor: user,
      requestId: _requiredInt(request.payload, 'id'),
      comment: _requiredString(request.payload, 'comment'),
    );
  });

  router.registerAuthenticated('requests.history', (request, user) async {
    final items = await history.forRequest(
      user,
      _requiredInt(request.payload, 'request_id'),
    );
    return {'history': items};
  });

  router.registerAuthenticated('requests.attach', (request, user) async {
    return attachments.attach(
      user,
      requestId: _requiredInt(request.payload, 'request_id'),
      fileName: _requiredString(request.payload, 'file_name'),
      contentType: _requiredString(request.payload, 'content_type'),
      dataBase64: _requiredString(request.payload, 'data'),
    );
  });

  router.registerAuthenticated('requests.list_attachments',
      (request, user) async {
    final items = await attachments.list(
      user,
      _requiredInt(request.payload, 'request_id'),
    );
    return {'attachments': items};
  });

  router.registerAuthenticated('requests.download_attachment',
      (request, user) async {
    return attachments.download(
      user,
      _requiredInt(request.payload, 'id'),
    );
  });
}

String _requiredString(Map<String, Object?> payload, String key) {
  final value = payload[key];
  if (value is! String) {
    throw ServiceException(ErrorCode.badRequest, 'Champ « $key » obligatoire');
  }
  return value;
}

String? _optionalString(Map<String, Object?> payload, String key) {
  final value = payload[key];
  if (value == null) return null;
  if (value is! String) {
    throw ServiceException(
      ErrorCode.badRequest,
      'Champ « $key » doit être une chaîne',
    );
  }
  return value;
}

int _requiredInt(Map<String, Object?> payload, String key) {
  final value = payload[key];
  if (value is! int) {
    throw ServiceException(
      ErrorCode.badRequest,
      'Champ « $key » entier obligatoire',
    );
  }
  return value;
}

int? _optionalInt(Map<String, Object?> payload, String key) {
  final value = payload[key];
  if (value == null) return null;
  if (value is! int) {
    throw ServiceException(
      ErrorCode.badRequest,
      'Champ « $key » doit être un entier',
    );
  }
  return value;
}
