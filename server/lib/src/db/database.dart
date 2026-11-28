import 'package:postgres/postgres.dart';

import 'package:noh_server/src/config.dart';

/// Connexion unique à PostgreSQL, partagée par les repositories.
class Database {
  Database._(this._connection);

  final Connection _connection;

  static Future<Database> open(DatabaseConfig config) async {
    final connection = await Connection.open(
      Endpoint(
        host: config.host,
        port: config.port,
        database: config.database,
        username: config.username,
        password: config.password,
      ),
      settings: ConnectionSettings(sslMode: SslMode.disable),
    );
    return Database._(connection);
  }

  /// Exécute [body] dans une transaction.
  /// Si [body] lève une exception, la transaction est annulée (ROLLBACK).
  Future<T> runInTransaction<T>(Future<T> Function(Session session) body) {
    return _connection.runTx((session) => body(session));
  }

  Future<Result> query(String sql, {Object? parameters}) {
    return _connection.execute(sql, parameters: parameters);
  }

  Future<void> close() => _connection.close();
}
