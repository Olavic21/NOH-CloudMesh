import 'package:noh_server/src/config.dart';
import 'package:noh_server/src/net/tcp_server.dart';
import 'package:noh_server/src/net/ws_server.dart';

void main() {
  runServer();
}

Future<void> runServer() async {
  print('Starting N.O.H. CloudMesh server...');

  final tcpServer = TcpServer(port: AppConfig.tcpPort);
  final wsServer = WsServer(port: AppConfig.wsPort);

  // Démarrer les deux transports en parallèle
  await Future.wait([
    tcpServer.start(),
    wsServer.start(),
  ]);

  print('N.O.H. CloudMesh server started '
      '(TCP:${AppConfig.tcpPort}, WS:${AppConfig.wsPort})');

  // Garder le serveur en cours d'exécution
  // Pour arrêter, appuyez sur Ctrl+C
  await Future.delayed(Duration(days: 365));
}
