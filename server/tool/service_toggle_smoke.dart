import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:web_socket_channel/web_socket_channel.dart';

Future<void> main() async {
  final pending = <String, Completer<Map<String, dynamic>>>{};
  final ch = WebSocketChannel.connect(
    Uri(scheme: 'ws', host: 'localhost', port: 4001, path: '/'),
  );
  ch.stream.listen((data) {
    final j = jsonDecode(data as String) as Map<String, dynamic>;
    pending.remove(j['request_id'])?.complete(j);
  });

  var seq = 0;
  Future<Map<String, dynamic>> call(String action,
      {String? token, Map<String, dynamic>? payload}) {
    final id = 's$seq';
    seq++;
    final c = Completer<Map<String, dynamic>>();
    pending[id] = c;
    ch.sink.add(jsonEncode({
      'request_id': id,
      'type': 'REQUEST',
      'action': action,
      'token': token,
      'payload': payload,
    }));
    return c.future.timeout(const Duration(seconds: 10));
  }

  final admin = await call('LOGIN',
      payload: {'username': 'admin', 'password': 'admin123'});
  final token = (admin['data'] as Map)['token'] as String;

  // Désactiver le service Finance (id 2)
  var r = await call('UPDATE_SERVICE', token: token, payload: {
    'service_id': 2,
    'is_active': false,
  });
  print('DESACTIVE: ${r['status']} ${r['data']}');

  // Réactiver
  r = await call('UPDATE_SERVICE', token: token, payload: {
    'service_id': 2,
    'is_active': true,
  });
  print('ACTIVATE: ${r['status']} ${r['data']}');

  // Tentative par un non-admin (étudiant)
  final student = await call('LOGIN',
      payload: {'username': 'etudiant', 'password': 'demo123'});
  final studentToken = (student['data'] as Map)['token'] as String;
  r = await call('UPDATE_SERVICE', token: studentToken, payload: {
    'service_id': 2,
    'is_active': false,
  });
  print('NON-ADMIN: ${r['status']} ${r['error']}');

  await ch.sink.close();
  exit(0);
}
