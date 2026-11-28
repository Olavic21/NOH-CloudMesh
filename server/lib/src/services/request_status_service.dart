import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/services/service_exception.dart';
import 'package:noh_server/src/services/status_transition.dart';

/// Changement de statut d'une demande par un agent de son service.
///
/// Tout se passe dans une seule transaction : verrou sur la ligne
/// (SELECT ... FOR UPDATE), mise à jour, puis écriture de l'historique.
class RequestStatusService {
  RequestStatusService(this._db);

  final Database _db;

  Future<Map<String, Object?>> transition({
    required AuthUser actor,
    required int requestId,
    required String toStatus,
    String? comment,
  }) async {
    final service = actor.service;
    if (!actor.isAgent || service == null) {
      throw ServiceException(
        ErrorCode.forbidden,
        'Réservé aux agents rattachés à un service',
      );
    }

    if (!StatusTransition.knownStatuses.contains(toStatus)) {
      throw ServiceException(
          ErrorCode.badRequest, 'Statut inconnu : $toStatus');
    }

    final trimmed = comment?.trim();
    final storedComment = (trimmed == null || trimmed.isEmpty) ? null : trimmed;

    if (StatusTransition.requiresComment(toStatus) && storedComment == null) {
      throw ServiceException(
        ErrorCode.badRequest,
        'Un commentaire est obligatoire pour le statut $toStatus',
      );
    }

    return _db.runInTransaction((session) async {
      final rows = await session.execute(
        'SELECT id, status, service FROM requests WHERE id = \$1 FOR UPDATE',
        parameters: [requestId],
      );

      // Hors du service de l'agent : même réponse qu'une demande inexistante.
      if (rows.isEmpty || rows.first[2] != service) {
        throw ServiceException(ErrorCode.notFound, 'Demande introuvable');
      }

      final from = rows.first[1] as String;
      if (!StatusTransition.isAllowed(from, toStatus)) {
        throw ServiceException(
          ErrorCode.invalidTransition,
          'Transition interdite : $from vers $toStatus',
        );
      }

      final updated = await session.execute(
        'UPDATE requests SET status = \$2, updated_at = now() '
        'WHERE id = \$1 RETURNING id, status, updated_at',
        parameters: [requestId, toStatus],
      );

      await session.execute(
        'INSERT INTO request_history '
        '(request_id, from_status, to_status, actor_id, comment) '
        'VALUES (\$1, \$2, \$3, \$4, \$5)',
        parameters: [requestId, from, toStatus, actor.id, storedComment],
      );

      final row = updated.first.toColumnMap();
      return {
        'id': row['id'],
        'status': row['status'],
        'updated_at': (row['updated_at'] as DateTime).toUtc().toIso8601String(),
      };
    });
  }

  /// Réponse de l'étudiant à une demande d'information : NEEDS_INFO vers IN_REVIEW.
  Future<Map<String, Object?>> respond({
    required AuthUser actor,
    required int requestId,
    required String comment,
  }) async {
    if (!actor.isStudent) {
      throw ServiceException(ErrorCode.forbidden, 'Réservé aux étudiants');
    }

    final trimmed = comment.trim();
    if (trimmed.isEmpty) {
      throw ServiceException(
        ErrorCode.badRequest,
        'La réponse ne peut pas être vide',
      );
    }

    return _db.runInTransaction((session) async {
      final rows = await session.execute(
        'SELECT id, status FROM requests '
        'WHERE id = \$1 AND student_id = \$2 FOR UPDATE',
        parameters: [requestId, actor.id],
      );
      if (rows.isEmpty) {
        throw ServiceException(ErrorCode.notFound, 'Demande introuvable');
      }

      final from = rows.first[1] as String;
      if (from != 'NEEDS_INFO') {
        throw ServiceException(
          ErrorCode.invalidTransition,
          "Aucune demande d'information en attente",
        );
      }

      final updated = await session.execute(
        'UPDATE requests SET status = \$2, updated_at = now() '
        'WHERE id = \$1 RETURNING id, status, updated_at',
        parameters: [requestId, 'IN_REVIEW'],
      );

      await session.execute(
        'INSERT INTO request_history '
        '(request_id, from_status, to_status, actor_id, comment) '
        'VALUES (\$1, \$2, \$3, \$4, \$5)',
        parameters: [requestId, from, 'IN_REVIEW', actor.id, trimmed],
      );

      final row = updated.first.toColumnMap();
      return {
        'id': row['id'],
        'status': row['status'],
        'updated_at': (row['updated_at'] as DateTime).toUtc().toIso8601String(),
      };
    });
  }
}
