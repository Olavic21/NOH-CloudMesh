import 'package:noh_server/src/auth/auth_user.dart';

/// Résout un jeton de session en utilisateur.
/// L'implémentation PostgreSQL (table sessions, token_hash) vient du module d'authentification.
abstract interface class Authenticator {
  /// Renvoie null si le jeton est inconnu ou expiré.
  Future<AuthUser?> userForToken(String token);
}
