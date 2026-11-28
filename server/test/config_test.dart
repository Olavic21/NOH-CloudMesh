import 'package:noh_server/src/config.dart';
import 'package:test/test.dart';

void main() {
  group('DatabaseConfig.fromEnvironment', () {
    test('lit toutes les variables', () {
      final config = DatabaseConfig.fromEnvironment({
        'POSTGRES_HOST': 'db.local',
        'POSTGRES_PORT': '6543',
        'POSTGRES_USER': 'noh',
        'POSTGRES_PASSWORD': 'secret',
        'POSTGRES_DB': 'noh_cloudmesh',
      });

      expect(config, isNotNull);
      expect(config!.host, 'db.local');
      expect(config.port, 6543);
      expect(config.username, 'noh');
      expect(config.password, 'secret');
      expect(config.database, 'noh_cloudmesh');
    });

    test('applique les valeurs par défaut', () {
      final config = DatabaseConfig.fromEnvironment({
        'POSTGRES_PASSWORD': 'secret',
        'POSTGRES_DB': 'noh_cloudmesh',
      });

      expect(config!.host, 'localhost');
      expect(config.port, 5432);
      expect(config.username, 'postgres');
    });

    test('renvoie null si le mot de passe manque', () {
      expect(
        DatabaseConfig.fromEnvironment({'POSTGRES_DB': 'noh_cloudmesh'}),
        isNull,
      );
    });

    test('renvoie null si la base est vide', () {
      expect(
        DatabaseConfig.fromEnvironment({
          'POSTGRES_DB': '',
          'POSTGRES_PASSWORD': 'secret',
        }),
        isNull,
      );
    });

    test('renvoie null si le port n\'est pas un nombre', () {
      expect(
        DatabaseConfig.fromEnvironment({
          'POSTGRES_PORT': 'abc',
          'POSTGRES_DB': 'noh_cloudmesh',
          'POSTGRES_PASSWORD': 'secret',
        }),
        isNull,
      );
    });
  });
}
