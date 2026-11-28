import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/services/request_queries.dart';

/// Chronologie d'une demande. Même périmètre que requests.get.
class RequestHistory {
  RequestHistory(this._db, this._queries);

  final Database _db;
  final RequestQueries _queries;

  Future<List<Map<String, Object?>>> forRequest(
    AuthUser actor,
    int requestId,
  ) async {
    await _queries.get(actor, requestId);

    final result = await _db.query(
      'SELECT h.from_status, h.to_status, h.comment, h.created_at, '
      'u.username AS actor '
      'FROM request_history h LEFT JOIN users u ON u.id = h.actor_id '
      'WHERE h.request_id = \$1 ORDER BY h.id',
      parameters: [requestId],
    );

    return [
      for (final row in result) _toPayload(row.toColumnMap()),
    ];
  }

  Map<String, Object?> _toPayload(Map<String, dynamic> c) => {
        'from_status': c['from_status'],
        'to_status': c['to_status'],
        'comment': c['comment'],
        'actor': c['actor'],
        'created_at': (c['created_at'] as DateTime).toUtc().toIso8601String(),
      };
}
