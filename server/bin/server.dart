import 'dart:io';

import 'package:noh_server/src/auth/db_authenticator.dart';
import 'package:noh_server/src/config.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/dispatch/routes.dart';
import 'package:noh_server/src/net/server.dart';

Future<void> main() async {
  final config = DatabaseConfig.fromEnvironment(Platform.environment);
  if (config == null) {
    stderr.writeln('POSTGRES_DB et POSTGRES_PASSWORD doivent être définies.');
    exitCode = 1;
    return;
  }

  final db = await Database.open(config);
  final server = await startServer(
    router: buildRouter(authenticator: DbAuthenticator(db), database: db),
    port: 4000,
  );
  stdout.writeln('Serveur en écoute sur le port ${server.port}');
}
