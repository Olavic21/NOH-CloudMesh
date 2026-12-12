import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:web_socket_channel/web_socket_channel.dart';

/// Test E2E du push temps réel :
/// - connexion A : étudiant
/// - connexion B : agent
/// L'étudiant soumet une demande → B doit recevoir un EVENT
/// REQUEST_SUBMITTED sans avoir rien demandé.
/// L'agent change le statut → A doit recevoir un EVENT NOTIFICATION.
Future<void> main() async {
  final eventsA = <Map<String, dynamic>>[];
  final eventsB = <Map<String, dynamic>>[];
  final pendingA = <String, Completer<Map<String, dynamic>>>{};
  final pendingB = <String, Completer<Map<String, dynamic>>>{};

  WebSocketChannel connect(
    List<Map<String, dynamic>> events,
    Map<String, Completer<Map<String, dynamic>>> pending,
  ) {
    final ch = WebSocketChannel.connect(
      Uri(scheme: 'ws', host: 'localhost', port: 4001, path: '/'),
    );
    ch.stream.listen((data) {
      final j = jsonDecode(data as String) as Map<String, dynamic>;
      if (j['type'] == 'EVENT') {
        events.add(j);
        print('  >> EVENT reçu: ${j['event']}');
      } else {
        pending.remove(j['request_id'])?.complete(j);
      }
    });
    return ch;
  }

  var seq = 0;
  Future<Map<String, dynamic>> call(
    WebSocketChannel ch,
    Map<String, Completer<Map<String, dynamic>>> pending,
    String action, {
    String? token,
    Map<String, dynamic>? payload,
  }) {
    final id = 'r$seq';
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

  final chA = connect(eventsA, pendingA); // étudiant
  final chB = connect(eventsB, pendingB); // agent

  // Logins
  var rA = await call(chA, pendingA, 'LOGIN',
      payload: {'username': 'etudiant', 'password': 'demo123'});
  final tokenA = (rA['data'] as Map)['token'] as String;
  print('LOGIN étudiant OK');

  var rB = await call(chB, pendingB, 'LOGIN',
      payload: {'username': 'agent', 'password': 'demo123'});
  final tokenB = (rB['data'] as Map)['token'] as String;
  print('LOGIN agent OK');

  // L'étudiant soumet une demande → push attendu sur B
  rA = await call(chA, pendingA, 'SUBMIT_REQUEST', token: tokenA, payload: {
    'request_type': 'ATTESTATION_SCOLARITE',
    'description': 'Test notifications temps réel',
    'service_id': 10,
  });
  final requestId =
      ((rA['data'] as Map)['request'] as Map)['id'] as int;
  print('SUBMIT_REQUEST OK id=$requestId');

  await Future.delayed(const Duration(seconds: 1));
  // L'agent reçoit un EVENT NOTIFICATION dont le payload.event_type
  // vaut REQUEST_SUBMITTED
  final pushedB = eventsB.where((e) =>
      e['event'] == 'NOTIFICATION' &&
      (e['payload'] as Map?)?['event_type'] == 'REQUEST_SUBMITTED');
  print('Push nouvelle demande sur agent: ${pushedB.isNotEmpty ? "OUI" : "NON"}');

  // L'agent prend en charge → push NOTIFICATION attendu sur A
  rB = await call(chB, pendingB, 'UPDATE_REQUEST_STATUS', token: tokenB,
      payload: {
        'request_id': requestId,
        'new_status': 'IN_REVIEW',
      });
  print('STATUS->IN_REVIEW: ${rB['status']}');

  await Future.delayed(const Duration(seconds: 1));
  final pushedA = eventsA.where((e) => e['event'] == 'NOTIFICATION');
  print('Push NOTIFICATION sur étudiant: ${pushedA.isNotEmpty ? "OUI" : "NON"}');
  if (pushedA.isNotEmpty) {
    final notif = pushedA.first['payload'] as Map;
    print('  event_type: ${notif['event_type']}');
    print('  titre: ${(notif['payload'] as Map?)?['title']}');
  }

  await chA.sink.close();
  await chB.sink.close();
  exit(0);
}
