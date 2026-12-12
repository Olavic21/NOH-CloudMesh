/// Service de connexion à la base de données PostgreSQL.
library;

import 'package:postgres/postgres.dart';

import '../src/config.dart';

/// Service singleton pour la connexion PostgreSQL.
class DatabaseService {
  DatabaseService._();

  static final DatabaseService _instance = DatabaseService._();
  static DatabaseService get instance => _instance;

  Connection? _connection;
  Future<void>? _connecting;

  /// Connexion active à la base de données.
  Connection get connection {
    if (_connection == null) {
      throw StateError('Database not connected. Call connect() first.');
    }
    return _connection!;
  }

  /// État de la connexion.
  bool get isConnected => _connection != null && _connection!.isOpen;

  /// Connecte à la base de données PostgreSQL.
  ///
  /// Les paramètres peuvent être surchargés via des arguments.
  Future<void> connect({
    String? host,
    int? port,
    String? database,
    String? username,
    String? password,
  }) async {
    if (isConnected) {
      return;
    }

    // Évite les connexions concurrentes (TCP + WebSocket démarrent ensemble)
    _connecting ??= _doConnect(
      host: host,
      port: port,
      database: database,
      username: username,
      password: password,
    );
    try {
      await _connecting;
    } catch (_) {
      _connecting = null;
      rethrow;
    }
  }

  Future<void> _doConnect({
    String? host,
    int? port,
    String? database,
    String? username,
    String? password,
  }) async {
    _connection = await Connection.open(
      Endpoint(
        host: host ?? AppConfig.dbHost,
        port: port ?? AppConfig.dbPort,
        database: database ?? AppConfig.dbName,
        username: username ?? AppConfig.dbUser,
        password: password ?? AppConfig.dbPassword,
      ),
      settings: ConnectionSettings(sslMode: SslMode.disable),
    );

    print('Connected to PostgreSQL database: ${database ?? AppConfig.dbName}');
    _connecting = null;
  }

  /// Ferme la connexion à la base de données.
  Future<void> close() async {
    if (_connection != null && _connection!.isOpen) {
      await _connection!.close();
      _connection = null;
      print('Database connection closed.');
    }
  }

  /// Exécute une requête SQL et retourne le résultat brut.
  ///
  /// Les paramètres nommés utilisent la syntaxe @nom dans la requête.
  /// Sql.named est requis par le package postgres pour les Maps de paramètres.
  Future<Result> execute(
    String query, {
    Map<String, dynamic>? parameters,
  }) async {
    if (!isConnected) {
      throw StateError('Database not connected.');
    }

    final sql = parameters != null ? Sql.named(query) : query;
    return await connection.execute(sql, parameters: parameters);
  }

  /// Exécute une requête SQL et retourne la première ligne.
  Future<Map<String, dynamic>?> queryOne(
    String query, {
    Map<String, dynamic>? parameters,
  }) async {
    final result = await execute(query, parameters: parameters);
    if (result.isEmpty) return null;
    return result.first.toColumnMap();
  }

  /// Exécute une requête SQL et retourne toutes les lignes.
  Future<List<Map<String, dynamic>>> queryAll(
    String query, {
    Map<String, dynamic>? parameters,
  }) async {
    final result = await execute(query, parameters: parameters);
    return result.map((row) => row.toColumnMap()).toList();
  }

  /// Exécute [fn] dans une transaction PostgreSQL (atomique).
  ///
  /// En cas d'exception dans [fn], la transaction est annulée (ROLLBACK).
  /// Dans [fn], utiliser `tx.execute(Sql.named(query), parameters: params)`
  /// pour les requêtes paramétrées.
  Future<T> runTransaction<T>(Future<T> Function(TxSession tx) fn) {
    if (!isConnected) {
      throw StateError('Database not connected.');
    }
    return connection.runTx(fn);
  }

  /// Exécute une requête UPDATE ou DELETE et retourne le nombre de lignes affectées.
  Future<int> executeUpdate(
    String query, {
    Map<String, dynamic>? parameters,
  }) async {
    final result = await execute(query, parameters: parameters);
    return result.affectedRows;
  }
}
