/// Utilisateur authentifié, résolu à partir du jeton par le routeur.
final class AuthUser {
  const AuthUser({required this.id, required this.role, this.service});

  final int id;

  /// STUDENT, AGENT ou ADMIN (valeurs de docs/protocole.md).
  final String role;

  /// Code du service de l'agent (ex. SCOLARITE). Null pour les autres rôles.
  final String? service;

  bool get isStudent => role == 'STUDENT';
  bool get isAgent => role == 'AGENT';
}
