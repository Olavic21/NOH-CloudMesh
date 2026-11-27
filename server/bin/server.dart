import 'package:noh_server/src/net/tcp_server.dart';

void main() {
  print('MAIN STARTED');
  runServer();
}

Future<void> runServer() async {
  print('Starting server...');
  print('Creating TcpServer...');
  final server = TcpServer(port: 4000);
  print('Calling start()...');
  await server.start();
  print('N.O.H. CloudMesh server started');

  // Garder le serveur en cours d'exécution
  // Pour arrêter, appuyez sur Ctrl+C
  await Future.delayed(Duration(days: 365));
}