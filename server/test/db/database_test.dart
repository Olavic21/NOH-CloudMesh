import 'dart:io';

import 'package:noh_server/src/config.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:test/test.dart';

/// Ces tests exigent un PostgreSQL joignable, configuré par POSTGRES_*.
/// Ils sont ignorés si la configuration est absente (poste sans base).
void main() {
  final config = DatabaseConfig.fromEnvironment(Platform.environment);

  group('Database', () {
    late Database db;

    setUpAll(() async {
      db = await Database.open(config!);
    });

    tearDownAll(() async {
      await db.close();
    });

    test('la connexion répond', () async {
      final result = await db.query('SELECT 1');
      expect(result.first.first, equals(1));
    });

    test('une transaction annulée ne laisse aucune trace', () async {
      try {
        await db.runInTransaction((session) async {
          await session.execute(
            'CREATE TEMP TABLE t_rollback (x INT)',
          );
          throw StateError('annulation volontaire');
        });
      } on StateError {
        // attendu
      }

      final result = await db.query(
        "SELECT to_regclass('pg_temp.t_rollback') IS NULL",
      );
      expect(result.first.first, isTrue);
    });
  }, skip: config == null ? 'POSTGRES_* non configuré' : false);
}
