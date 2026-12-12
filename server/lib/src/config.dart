/// Configuration centrale du serveur N.O.H. CloudMesh.
library;

import 'dart:io';

/// Configuration du serveur, surchargeable via variables d'environnement.
class AppConfig {
  AppConfig._();

  /// Port du serveur TCP brut (Length-Prefix Framing).
  static const int tcpPort = 4000;

  /// Port du serveur WebSocket (clients web et mobiles).
  static const int wsPort = 4001;

  /// Hôte PostgreSQL.
  static String get dbHost =>
      Platform.environment['PGHOST'] ?? 'localhost';

  /// Port PostgreSQL.
  static int get dbPort =>
      int.tryParse(Platform.environment['PGPORT'] ?? '') ?? 5432;

  /// Nom de la base de données.
  static String get dbName =>
      Platform.environment['PGDATABASE'] ?? 'noh_cloudmesh';

  /// Utilisateur PostgreSQL.
  static String get dbUser =>
      Platform.environment['PGUSER'] ?? 'noh';

  /// Mot de passe PostgreSQL.
  static String get dbPassword =>
      Platform.environment['PGPASSWORD'] ?? 'noh123';
}
