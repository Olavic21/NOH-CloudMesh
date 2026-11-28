/// Paramètres de connexion à PostgreSQL, lus dans l'environnement.
/// Aucune valeur sensible n'est codée en dur.
class DatabaseConfig {
  const DatabaseConfig({
    required this.host,
    required this.port,
    required this.database,
    required this.username,
    required this.password,
  });

  final String host;
  final int port;
  final String database;
  final String username;
  final String password;

  /// Renvoie null si une variable obligatoire est absente ou invalide.
  /// Obligatoires : POSTGRES_DB et POSTGRES_PASSWORD.
  /// Facultatives : POSTGRES_HOST (localhost), POSTGRES_PORT (5432), POSTGRES_USER (postgres).
  static DatabaseConfig? fromEnvironment(Map<String, String> env) {
    final database = env['POSTGRES_DB'];
    final password = env['POSTGRES_PASSWORD'];
    if (database == null || database.isEmpty || password == null) {
      return null;
    }

    final port = int.tryParse(env['POSTGRES_PORT'] ?? '5432');
    if (port == null) {
      return null;
    }

    return DatabaseConfig(
      host: env['POSTGRES_HOST'] ?? 'localhost',
      port: port,
      database: database,
      username: env['POSTGRES_USER'] ?? 'postgres',
      password: password,
    );
  }
}
