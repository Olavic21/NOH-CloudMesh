import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:web_socket_channel/web_socket_channel.dart';

/// Client WS minimal pour tester le module demandes de bout en bout.
class WsTestClient {
  WsTestClient() {
    _channel = WebSocketChannel.connect(
      Uri(scheme: 'ws', host: 'localhost', port: 4001, path: '/'),
    );
    _channel.stream.listen((data) {
      final json = jsonDecode(data as String) as Map<String, dynamic>;
      // Ignorer les événements pushés (pas de request_id)
      if (json['type'] == 'EVENT') return;
      final completer = _pending.remove(json['request_id'] as String);
      completer?.complete(json);
    });
  }

  late final WebSocketChannel _channel;
  final Map<String, Completer<Map<String, dynamic>>> _pending = {};
  int _seq = 0;
  String? token;

  Future<Map<String, dynamic>> call(
    String action, {
    Map<String, dynamic>? payload,
    bool auth = true,
  }) {
    final id = 't${_seq++}';
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    _channel.sink.add(jsonEncode({
      'request_id': id,
      'type': 'REQUEST',
      'action': action,
      'token': auth ? token : null,
      'payload': payload,
    }));
    return completer.future.timeout(const Duration(seconds: 10));
  }

  Future<bool> login(String username, String password) async {
    final res = await call('LOGIN',
        payload: {'username': username, 'password': password}, auth: false);
    if (res['status'] != 'SUCCESS') {
      print('LOGIN $username FAILED: ${res['error']}');
      return false;
    }
    token = (res['data'] as Map)['token'] as String;
    print('LOGIN $username OK');
    return true;
  }
}

Future<void> main() async {
  final student = WsTestClient();
  final agent = WsTestClient();

  // 1. Login étudiant + agent
  if (!await student.login('etudiant', 'demo123')) exit(1);
  if (!await agent.login('agent', 'demo123')) exit(1);

  // 2. Services
  final services = await student.call('GET_SERVICES');
  print('GET_SERVICES: ${services['status']} -> ${(services['data'] as Map)['services']}');
  final serviceId = ((services['data'] as Map)['services'] as List)
      .firstWhere((s) => s['name'] == 'Scolarité')['id'] as int;

  // 3. Soumettre une demande
  final submit = await student.call('SUBMIT_REQUEST', payload: {
    'request_type': 'ATTESTATION_SCOLARITE',
    'description': 'Attestation pour bourse Erasmus',
    'service_id': serviceId,
  });
  print('SUBMIT_REQUEST: ${submit['status']} -> ${submit['data'] ?? submit['error']}');
  final requestId =
      ((submit['data'] as Map)['request'] as Map)['id'] as int;

  // 4. Mes demandes (étudiant)
  final mine = await student.call('GET_MY_REQUESTS');
  print('GET_MY_REQUESTS: ${mine['status']} -> '
      '${((mine['data'] as Map)['requests'] as List).length} demande(s)');

  // 5. Demandes du service (agent)
  final serviceReqs = await agent.call('GET_SERVICE_REQUESTS');
  final reqs = (serviceReqs['data'] as Map)['requests'] as List;
  print('GET_SERVICE_REQUESTS: ${serviceReqs['status']} -> ${reqs.length} demande(s)');

  // 6. Détails (agent)
  final details = await agent.call('GET_REQUEST_DETAILS',
      payload: {'request_id': requestId});
  print('GET_REQUEST_DETAILS: ${details['status']} '
      'history=${((details['data'] as Map)['history'] as List).length}');

  // 7. Transition : SUBMITTED -> IN_REVIEW
  var upd = await agent.call('UPDATE_REQUEST_STATUS', payload: {
    'request_id': requestId,
    'new_status': 'IN_REVIEW',
  });
  print('STATUS->IN_REVIEW: ${upd['status']} ${upd['error'] ?? ''}');

  // 8. Transition invalide : IN_REVIEW -> SUBMITTED
  upd = await agent.call('UPDATE_REQUEST_STATUS', payload: {
    'request_id': requestId,
    'new_status': 'SUBMITTED',
  });
  print('STATUS->SUBMITTED (invalide): ${upd['status']} ${upd['error']}');

  // 9. REJECTED sans commentaire -> doit échouer
  upd = await agent.call('UPDATE_REQUEST_STATUS', payload: {
    'request_id': requestId,
    'new_status': 'REJECTED',
  });
  print('STATUS->REJECTED sans commentaire: ${upd['status']} ${upd['error']}');

  // 10. REJECTED avec commentaire -> succès
  upd = await agent.call('UPDATE_REQUEST_STATUS', payload: {
    'request_id': requestId,
    'new_status': 'REJECTED',
    'comment': 'Documents insuffisants',
  });
  print('STATUS->REJECTED avec commentaire: ${upd['status']} '
      '${upd['error'] ?? ((upd['data'] as Map)['request'] as Map)['status']}');

  // 11. L'étudiant ne peut pas traiter
  upd = await student.call('UPDATE_REQUEST_STATUS', payload: {
    'request_id': requestId,
    'new_status': 'IN_REVIEW',
  });
  print('STATUS par étudiant: ${upd['status']} ${upd['error']}');

  // 12. Upload pièce jointe (petit PDF factice)
  final pdfBytes = utf8.encode('%PDF-1.4 fake content for test');
  final up = await student.call('UPLOAD_ATTACHMENT', payload: {
    'request_id': requestId,
    'file_name': 'test.pdf',
    'mime_type': 'application/pdf',
    'content_base64': base64Encode(pdfBytes),
  });
  print('UPLOAD_ATTACHMENT: ${up['status']} ${up['error'] ?? up['data']}');
  final attachmentId =
      ((up['data'] as Map)['attachment'] as Map)['id'] as int;

  // 13. Download pièce jointe
  final down = await student.call('DOWNLOAD_ATTACHMENT',
      payload: {'attachment_id': attachmentId});
  print('DOWNLOAD_ATTACHMENT: ${down['status']} '
      'size=${((down['data'] as Map)['attachment'] as Map)['file_size']}');

  await Future.delayed(const Duration(milliseconds: 500));
  exit(0);
}
