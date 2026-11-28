import 'dart:convert';
import 'dart:typed_data';

import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/services/request_queries.dart';
import 'package:noh_server/src/services/service_exception.dart';

/// Pièces jointes d'une demande. Seul l'étudiant propriétaire peut en ajouter,
/// tant que la demande est ouverte.
class RequestAttachments {
  RequestAttachments(this._db, this._queries);

  final Database _db;
  final RequestQueries _queries;

  static const maxBytes = 512 * 1024;
  static const _contentTypes = {'application/pdf', 'image/png', 'image/jpeg'};
  static const _openStatuses = {'SUBMITTED', 'IN_REVIEW', 'NEEDS_INFO'};

  Future<Map<String, Object?>> attach(
    AuthUser actor, {
    required int requestId,
    required String fileName,
    required String contentType,
    required String dataBase64,
  }) async {
    if (!actor.isStudent) {
      throw ServiceException(ErrorCode.forbidden, 'Réservé aux étudiants');
    }

    final name = fileName.trim();
    if (name.isEmpty || name.length > 255) {
      throw ServiceException(ErrorCode.badRequest, 'Nom de fichier invalide');
    }
    if (!_contentTypes.contains(contentType)) {
      throw ServiceException(
        ErrorCode.badRequest,
        'Format non accepté (PDF, PNG ou JPEG)',
      );
    }

    final bytes = _decode(dataBase64);
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw ServiceException(
        ErrorCode.badRequest,
        'Fichier vide ou supérieur à 512 Ko',
      );
    }

    final owned = await _db.query(
      'SELECT status FROM requests WHERE id = \$1 AND student_id = \$2',
      parameters: [requestId, actor.id],
    );
    if (owned.isEmpty) {
      throw ServiceException(ErrorCode.notFound, 'Demande introuvable');
    }
    if (!_openStatuses.contains(owned.first[0] as String)) {
      throw ServiceException(
        ErrorCode.conflict,
        "La demande n'accepte plus de pièces",
      );
    }

    final inserted = await _db.query(
      'INSERT INTO request_attachments '
      '(request_id, uploaded_by, file_name, content_type, size_bytes, content) '
      'VALUES (\$1, \$2, \$3, \$4, \$5, \$6) '
      'RETURNING id, file_name, content_type, size_bytes, created_at',
      parameters: [requestId, actor.id, name, contentType, bytes.length, bytes],
    );
    return _meta(inserted.first.toColumnMap());
  }

  /// Liste des pièces d'une demande visible par l'utilisateur.
  Future<List<Map<String, Object?>>> list(AuthUser actor, int requestId) async {
    await _queries.get(actor, requestId);

    final result = await _db.query(
      'SELECT id, file_name, content_type, size_bytes, created_at '
      'FROM request_attachments WHERE request_id = \$1 ORDER BY id',
      parameters: [requestId],
    );
    return [for (final row in result) _meta(row.toColumnMap())];
  }

  /// Contenu d'une pièce, en base64, si la demande est visible par l'utilisateur.
  Future<Map<String, Object?>> download(
      AuthUser actor, int attachmentId) async {
    final result = await _db.query(
      'SELECT id, request_id, file_name, content_type, content '
      'FROM request_attachments WHERE id = \$1',
      parameters: [attachmentId],
    );
    if (result.isEmpty) {
      throw ServiceException(ErrorCode.notFound, 'Pièce introuvable');
    }

    final row = result.first.toColumnMap();
    await _queries.get(actor, row['request_id'] as int);

    return {
      'id': row['id'],
      'file_name': row['file_name'],
      'content_type': row['content_type'],
      'data': base64Encode(row['content'] as Uint8List),
    };
  }

  Uint8List _decode(String data) {
    try {
      return base64Decode(data);
    } on FormatException {
      throw ServiceException(ErrorCode.badRequest, 'Contenu base64 invalide');
    }
  }

  Map<String, Object?> _meta(Map<String, dynamic> c) => {
        'id': c['id'],
        'file_name': c['file_name'],
        'content_type': c['content_type'],
        'size_bytes': c['size_bytes'],
        'created_at': (c['created_at'] as DateTime).toUtc().toIso8601String(),
      };
}
