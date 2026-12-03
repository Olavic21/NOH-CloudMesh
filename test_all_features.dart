import 'dart:async';
import 'dart:convert';
import 'dart:io';

// Test complet de toutes les fonctionnalités d'authentification.
// Teste : LOGIN, GET_PROFILE, UPDATE_PROFILE, LIST_USERS,
// CREATE_USER, UPDATE_USER, DELETE_USER, LOGOUT.

List<int> _buffer = [];
Socket? _socket;
int _reqId = 0;

// Routeur : request_id -> Completer en attente
final Map<String, Completer<Map<String, dynamic>>> _pending = {};

List<Map<String, dynamic>> _extractMessages(List<int> data) {
  _buffer.addAll(data);
  final messages = <Map<String, dynamic>>[];
  while (_buffer.length >= 4) {
    final length = (_buffer[0] << 24) |
        (_buffer[1] << 16) |
        (_buffer[2] << 8) |
        _buffer[3];
    if (_buffer.length < 4 + length) break;
    final body = _buffer.sublist(4, 4 + length);
    _buffer.removeRange(0, 4 + length);
    messages.add(jsonDecode(utf8.decode(body)) as Map<String, dynamic>);
  }
  return messages;
}

void _onData(List<int> data) {
  final messages = _extractMessages(data);
  for (final msg in messages) {
    final id = msg['request_id'] as String?;
    if (id != null && _pending.containsKey(id)) {
      _pending.remove(id)!.complete(msg);
    }
  }
}

/// Envoie une requête et attend la réponse.
Future<Map<String, dynamic>> sendRequest(
  String action, {
  String? token,
  Map<String, dynamic>? payload,
}) async {
  final requestId = 'test-${++_reqId}';
  final request = {
    'type': 'REQUEST',
    'request_id': requestId,
    'action': action,
    'token': token,
    'payload': payload,
  };

  final body = utf8.encode(jsonEncode(request));
  final frame = <int>[
    (body.length >> 24) & 0xFF,
    (body.length >> 16) & 0xFF,
    (body.length >> 8) & 0xFF,
    body.length & 0xFF,
    ...body,
  ];

  final completer = Completer<Map<String, dynamic>>();
  _pending[requestId] = completer;
  _socket!.add(frame);

  return completer.future.timeout(
    Duration(seconds: 5),
    onTimeout: () {
      _pending.remove(requestId);
      return {
        'request_id': requestId,
        'status': 'TIMEOUT',
        'error': 'No response received',
      };
    },
  );
}

void printResult(String testName, Map<String, dynamic> response,
    {bool expectSuccess = true}) {
  final status = response['status'];
  final ok = expectSuccess ? status == 'SUCCESS' : status != 'SUCCESS';
  final icon = ok ? 'PASS' : 'FAIL';
  print('[$icon] $testName -> $status'
      '${response['error'] != null ? ' (${response['error']})' : ''}');
  if (!ok) {
    print('     Response: ${jsonEncode(response)}');
  }
}

Future<void> main() async {
  try {
    _socket = await Socket.connect('localhost', 4000);
    _socket!.listen(_onData);
    print('=== Connecté au serveur localhost:4000 ===\n');

    // 1. LOGIN admin
    final loginResp = await sendRequest('LOGIN', payload: {
      'username': 'admin',
      'password': 'admin123',
    });
    printResult('LOGIN admin', loginResp);

    if (loginResp['status'] != 'SUCCESS') {
      print('\nLogin échoué, arrêt des tests.');
      _socket!.close();
      return;
    }

    final token = loginResp['data']['token'] as String;
    final user = loginResp['data']['user'];
    print('     Token: ${token.substring(0, 20)}...');
    print('     User: ${user['username']} (${user['role']})\n');

    // 2. GET_PROFILE
    final profileResp = await sendRequest('GET_PROFILE', token: token);
    printResult('GET_PROFILE', profileResp);
    if (profileResp['status'] == 'SUCCESS') {
      final u = profileResp['data']['user'];
      print('     Profile: ${u['username']} - ${u['email']}');
    }

    // 3. UPDATE_PROFILE
    final updateResp = await sendRequest('UPDATE_PROFILE', token: token, payload: {
      'full_name': 'Administrateur Test',
      'email': 'admin@noh.edu',
    });
    printResult('UPDATE_PROFILE', updateResp);

    // 4. LIST_USERS (admin)
    final listResp = await sendRequest('LIST_USERS', token: token);
    printResult('LIST_USERS', listResp);
    if (listResp['status'] == 'SUCCESS') {
      final users = listResp['data']['users'] as List;
      print('     ${users.length} utilisateur(s) trouvé(s)');
    }

    // 5. CREATE_USER
    final testUsername = 'testuser${DateTime.now().millisecondsSinceEpoch % 100000}';
    final testEmail = '$testUsername@noh.edu';
    final createResp = await sendRequest('CREATE_USER', token: token, payload: {
      'username': testUsername,
      'email': testEmail,
      'password': 'test123',
      'role': 'STUDENT',
      'full_name': 'Utilisateur Test',
    });
    printResult('CREATE_USER', createResp);
    final newUserId = createResp['data']?['user']?['id'];

    // 6. UPDATE_USER
    if (newUserId != null) {
      final updUserResp = await sendRequest('UPDATE_USER', token: token, payload: {
        'user_id': newUserId,
        'full_name': 'Utilisateur Modifié',
        'role': 'AGENT',
      });
      printResult('UPDATE_USER', updUserResp);
    } else {
      print('[SKIP] UPDATE_USER (pas d\'id utilisateur créé)');
    }

    // 7. LOGIN avec le nouvel utilisateur
    final login2Resp = await sendRequest('LOGIN', payload: {
      'username': testUsername,
      'password': 'test123',
    });
    printResult('LOGIN testuser', login2Resp);

    // 8. DELETE_USER
    if (newUserId != null) {
      final delResp = await sendRequest('DELETE_USER', token: token, payload: {
        'user_id': newUserId,
      });
      printResult('DELETE_USER', delResp);
    } else {
      print('[SKIP] DELETE_USER (pas d\'id utilisateur créé)');
    }

    // 9. LOGOUT
    final logoutResp = await sendRequest('LOGOUT', token: token);
    printResult('LOGOUT', logoutResp);

    // 10. Vérifier que le token est invalide après logout
    final afterLogoutResp = await sendRequest('GET_PROFILE', token: token);
    printResult('GET_PROFILE après LOGOUT (doit échouer)', afterLogoutResp,
        expectSuccess: false);

    // 11. Test sans token (doit échouer)
    final noTokenResp = await sendRequest('GET_PROFILE');
    printResult('GET_PROFILE sans token (doit échouer)', noTokenResp,
        expectSuccess: false);

    // 12. Mauvais mot de passe (doit échouer)
    final badLoginResp = await sendRequest('LOGIN', payload: {
      'username': 'admin',
      'password': 'wrongpassword',
    });
    printResult('LOGIN mauvais mot de passe (doit échouer)', badLoginResp,
        expectSuccess: false);

    print('\n=== Tests terminés ===');
    _socket!.close();
  } catch (e) {
    print('Erreur: $e');
    _socket?.close();
  }
}
