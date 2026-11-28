import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/services/service_exception.dart';
import 'package:postgres/postgres.dart';

/// Lecture des demandes, avec règles de visibilité.
///
/// Un étudiant ne voit que ses demandes. Un agent ne voit que celles de son service.
/// Une demande hors de portée répond NOT_FOUND : son existence n'est pas révélée.
class RequestQueries {
  RequestQueries(this._db);

  final Database _db;

  static const defaultLimit = 50;
  static const maxLimit = 100;

  static const _statuses = {
    'SUBMITTED',
    'IN_REVIEW',
    'NEEDS_INFO',
    'APPROVED',
    'REJECTED',
  };

   static const _columns =
      'id, reference, request_type, description, status, service, '
      'created_at, updated_at, '
      '(SELECT full_name FROM users WHERE users.id = requests.student_id) '
      'AS student_name';

  /// Demandes de l'étudiant connecté, les plus récentes d'abord.
  Future<List<Map<String, Object?>>> listMine(
    AuthUser actor, {
    int limit = defaultLimit,
    int offset = 0,
  }) async {
    if (!actor.isStudent) {
      throw ServiceException(ErrorCode.forbidden, 'Réservé aux étudiants');
    }
    _checkPage(limit, offset);

    final result = await _db.query(
      'SELECT $_columns FROM requests WHERE student_id = \$1 '
      'ORDER BY created_at DESC, id DESC LIMIT \$2 OFFSET \$3',
      parameters: [actor.id, limit, offset],
    );
    return [for (final row in result) _toPayload(row)];
  }

  /// Demandes du service de l'agent, filtrables par statut.
  Future<List<Map<String, Object?>>> listService(
    AuthUser actor, {
    String? status,
    int limit = defaultLimit,
    int offset = 0,
  }) async {
    final service = _agentService(actor);
    _checkPage(limit, offset);
    if (status != null && !_statuses.contains(status)) {
      throw ServiceException(ErrorCode.badRequest, 'Statut inconnu : $status');
    }

    final params = <Object?>[service, limit, offset];
    final statusClause =
        status == null ? '' : ' AND status = \$${params.length + 1}';
    if (status != null) {
      params.add(status);
    }

    final result = await _db.query(
      'SELECT $_columns FROM requests WHERE service = \$1$statusClause '
      'ORDER BY created_at DESC, id DESC LIMIT \$2 OFFSET \$3',
      parameters: params,
    );
    return [for (final row in result) _toPayload(row)];
  }

  /// Une demande, si elle est visible par l'utilisateur.
  Future<Map<String, Object?>> get(AuthUser actor, int id) async {
    final scope = _scope(actor);
    final result = await _db.query(
      'SELECT $_columns FROM requests WHERE id = \$1 AND ${scope.clause}',
      parameters: [id, scope.value],
    );
    if (result.isEmpty) {
      throw ServiceException(ErrorCode.notFound, 'Demande introuvable');
    }
    return _toPayload(result.first);
  }

  ({String clause, Object value}) _scope(AuthUser actor) {
    if (actor.isStudent) {
      return (clause: 'student_id = \$2', value: actor.id);
    }
    return (clause: 'service = \$2', value: _agentService(actor));
  }

  String _agentService(AuthUser actor) {
    final service = actor.service;
    if (!actor.isAgent || service == null) {
      throw ServiceException(
        ErrorCode.forbidden,
        'Réservé aux agents rattachés à un service',
      );
    }
    return service;
  }

  void _checkPage(int limit, int offset) {
    if (limit < 1 || limit > maxLimit) {
      throw ServiceException(
        ErrorCode.badRequest,
        'limit doit être entre 1 et $maxLimit',
      );
    }
    if (offset < 0) {
      throw ServiceException(
        ErrorCode.badRequest,
        'offset doit être positif ou nul',
      );
    }
  }

   Map<String, Object?> _toPayload(ResultRow row) {
    final column = row.toColumnMap();
    return {
      'id': column['id'],
      'reference': column['reference'],
      'request_type': column['request_type'],
      'description': column['description'],
      'status': column['status'],
      'service': column['service'],
      'student': column['student_name'],
      'created_at':
          (column['created_at'] as DateTime).toUtc().toIso8601String(),
      'updated_at':
          (column['updated_at'] as DateTime?)?.toUtc().toIso8601String(),
    };
  }
}
