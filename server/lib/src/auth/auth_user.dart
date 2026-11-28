/// Utilisateur authentifié. Fourni par le module d'authentification.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.role,
    this.service,
  });

  final int id;

  /// 'STUDENT' ou 'AGENT'.
  final String role;

  /// Service de l'agent, null pour un étudiant.
  final String? service;

  bool get isStudent => role == 'STUDENT';
  bool get isAgent => role == 'AGENT';
}
