import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:web_socket_channel/web_socket_channel.dart';

Future<void> main() async {
  Future<Map<String, dynamic>> call(
    WebSocketChannel ch,
    Map<String, Completer<Map<String, dynamic>>> pending,
    int seqBox,
    String action, {
    String? token,
    Map<String, dynamic>? payload,
  }) {
    final id = 'x$seqBox';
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

  String? adminToken;
  int studentId = 0;

  Future<void> run() async {
    final pending = <String, Completer<Map<String, dynamic>>>{};
    final ch = WebSocketChannel.connect(
      Uri(scheme: 'ws', host: 'localhost', port: 4001, path: '/'),
    );
    ch.stream.listen((data) {
      final j = jsonDecode(data as String) as Map<String, dynamic>;
      pending.remove(j['request_id'])?.complete(j);
    });
    var seq = 0;
    Future<Map<String, dynamic>> c(String action,
            {String? token, Map<String, dynamic>? payload}) =>
        call(ch, pending, seq++, action, token: token, payload: payload);

    // Login admin + etudiant
    var r = await c('LOGIN',
        payload: {'username': 'admin', 'password': 'admin123'});
    adminToken = ((r['data'] as Map)['user'] as Map).isEmpty
        ? null
        : (r['data'] as Map)['token'] as String;

    r = await c('LOGIN', payload: {'username': 'etudiant', 'password': 'demo123'});
    studentId = ((r['data'] as Map)['user'] as Map)['id'] as int;
    print('Logins OK (admin token: ${adminToken != null}, student id: $studentId)');

    // Suspendre l'étudiant
    r = await c('UPDATE_USER', token: adminToken, payload: {
      'user_id': studentId,
      'is_active': false,
    });
    print('SUSPEND: ${r['status']} '
        'is_active=${((r['data'] as Map)['user'] as Map)['is_active']}');

    // Login étudiant suspendu → doit échouer
    r = await c('LOGIN',
        payload: {'username': 'etudiant', 'password': 'demo123'});
    print('LOGIN suspendu: ${r['status']} ${r['error']}');

    // Réactiver
    r = await c('UPDATE_USER', token: adminToken, payload: {
      'user_id': studentId,
      'is_active': true,
    });
    print('ACTIVATE: ${r['status']} '
        'is_active=${((r['data'] as Map)['user'] as Map)['is_active']}');

    // Login à nouveau → doit réussir
    r = await c('UPDATE_USER', token: adminToken, payload: {
      'user_id': studentId,
      'password': 'demo123',
    });
    print('RESET MDP: ${r['status']}');

    await ch.sink.close();
  }

  await run();
  exit(0);
}
