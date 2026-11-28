import 'package:noh_server/src/dispatch/router.dart';

/// Table des actions du serveur. Chaque module ajoute ses routes ici.
Router buildRouter() {
  final router = Router();
  router.register('echo', (request) async => request.payload);
  return router;
}
