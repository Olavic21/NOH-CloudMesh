import 'dart:convert';
import 'dart:math';

import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/services/service_exception.dart';

/// Provisoire : auth.login, auth.logout et auth.me, selon l'accord du protocole.
/// Mots de passe en bcrypt (pgcrypto). Le jeton n'est jamais stocké : seul son SHA-256 l'est.
class AuthHandlers {
  AuthHandlers(this._db);

  final Database _db;

  /// `identifiant` est un nom d'utilisateur ou une adresse e-mail.
  Future<Map<String, Object?>> login(
      String identifiant, String password) async {
    final rows = await _db.query(
      'SELECT id, username, email, role, full_name, service FROM users '
      'WHERE (username = \$1 OR email = \$1) AND is_active '
      'AND password_hash = crypt(\$2, password_hash)',
      parameters: [identifiant, password],
    );
    if (rows.isEmpty) {
      throw ServiceException(ErrorCode.authInvalid, 'Identifiants incorrects');
    }

    final user = rows.first.toColumnMap();
    final token = _newToken();
    final session = await _db.query(
      'INSERT INTO sessions (user_id, token_hash, expires_at) '
      "VALUES (\$1, encode(digest(\$2, 'sha256'), 'hex'), now() + interval '12 hours') "
      'RETURNING expires_at',
      parameters: [user['id'], token],
    );

    return {
      'token': token,
      'expires_at': (session.first[0] as DateTime).toUtc().toIso8601String(),
      'user': _userPayload(user),
    };
  }

  Future<void> logout(String token) async {
    await _db.query(
      "DELETE FROM sessions WHERE token_hash = encode(digest(\$1, 'sha256'), 'hex')",
      parameters: [token],
    );
  }

  Future<Map<String, Object?>> me(AuthUser user) async {
    final rows = await _db.query(
      'SELECT id, username, email, role, full_name, service FROM users WHERE id = \$1',
      parameters: [user.id],
    );
    if (rows.isEmpty) {
      throw ServiceException(
          ErrorCode.authInvalid, 'Session invalide ou expirée');
    }
    return _userPayload(rows.first.toColumnMap());
  }

  Map<String, Object?> _userPayload(Map<String, dynamic> c) => {
        'id': c['id'],
        'username': c['username'],
        'email': c['email'],
        'role': c['role'],
        'full_name': c['full_name'],
        'service': c['service'],
      };

  String _newToken() {
    final random = Random.secure();
    return base64UrlEncode(List<int>.generate(32, (_) => random.nextInt(256)));
  }
}
