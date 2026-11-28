import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/auth/authenticator.dart';
import 'package:noh_server/src/db/database.dart';

/// Provisoire : résout un jeton via la table sessions.
/// Le jeton n'est jamais stocké : on compare son SHA-256 (token_hash).
/// Sera remplacé par l'authentificateur du module d'authentification.
final class DbAuthenticator implements Authenticator {
  DbAuthenticator(this._db);

  final Database _db;

  @override
  Future<AuthUser?> userForToken(String token) async {
    final result = await _db.query(
      'SELECT u.id, u.role, u.service FROM sessions s '
      'JOIN users u ON u.id = s.user_id '
      "WHERE s.token_hash = encode(digest(\$1, 'sha256'), 'hex') "
      'AND s.expires_at > now() AND u.is_active',
      parameters: [token],
    );
    if (result.isEmpty) {
      return null;
    }

    final row = result.first.toColumnMap();
    return AuthUser(
      id: row['id'] as int,
      role: row['role'] as String,
      service: row['service'] as String?,
    );
  }
}
