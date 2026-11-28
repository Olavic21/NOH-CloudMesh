import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/services/service_exception.dart';

/// Demande créée, telle que renvoyée au client.
class CreatedRequest {
  const CreatedRequest({
    required this.id,
    required this.reference,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final String reference;
  final String status;
  final DateTime createdAt;

  Map<String, Object?> toPayload() => {
        'id': id,
        'reference': reference,
        'status': status,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}

/// Logique métier des demandes administratives.
class RequestService {
  RequestService(this._db);

  final Database _db;

  static const maxDescriptionLength = 500;

  /// Crée une demande SUBMITTED et son entrée d'historique, dans une seule transaction.
  Future<CreatedRequest> create({
    required AuthUser actor,
    required String requestType,
    required String description,
  }) async {
    if (!actor.isStudent) {
      throw const ServiceException(
        ErrorCode.forbidden,
        'Seuls les étudiants peuvent soumettre une demande',
      );
    }

    final text = description.trim();
    if (text.isEmpty) {
      throw const ServiceException(
        ErrorCode.badRequest,
        'La description est obligatoire',
      );
    }
    if (text.length > maxDescriptionLength) {
      throw const ServiceException(
        ErrorCode.badRequest,
        'Description trop longue (500 caractères maximum)',
      );
    }

    return _db.runInTransaction((session) async {
      final typeRows = await session.execute(
        r'SELECT service FROM request_types WHERE code = $1 AND is_active',
        parameters: [requestType],
      );
      if (typeRows.isEmpty) {
        throw const ServiceException(
          ErrorCode.badRequest,
          'Type de demande inconnu',
        );
      }
      final service = typeRows.first[0] as String;

      final inserted = await session.execute(
        r'INSERT INTO requests (student_id, request_type, description, service) '
        r'VALUES ($1, $2, $3, $4) '
        r'RETURNING id, reference, status, created_at',
        parameters: [actor.id, requestType, text, service],
      );
      final row = inserted.first;
      final id = row[0] as int;
      final status = row[2] as String;

      await session.execute(
        r'INSERT INTO request_history (request_id, from_status, to_status, actor_id) '
        r'VALUES ($1, NULL, $2, $3)',
        parameters: [id, status, actor.id],
      );

      return CreatedRequest(
        id: id,
        reference: row[1] as String,
        status: status,
        createdAt: row[3] as DateTime,
      );
    });
  }
}
