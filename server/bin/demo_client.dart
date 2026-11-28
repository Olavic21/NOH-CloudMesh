import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _etudiant = 'demo-etudiant';
const _scolarite = 'demo-scolarite';
const _reclamations = 'demo-reclamations';

late StreamIterator<String> _lines;
late Socket _socket;
var _nextId = 1;

Future<Map<String, dynamic>> _call(
  String titre,
  String type, {
  String? token,
  Map<String, Object?> payload = const {},
}) async {
  final request = <String, Object?>{
    'id': _nextId++,
    'type': type,
    'payload': payload,
  };
  if (token != null) {
    request['token'] = token;
  }

  _socket.write('${jsonEncode(request)}\n');
  await _socket.flush();
  await _lines.moveNext();

  final response = jsonDecode(_lines.current) as Map<String, dynamic>;
  final ok = response['ok'] == true;
  final detail = ok
      ? _resume(response['payload'] as Map<String, dynamic>)
      : (response['error'] as Map<String, dynamic>)['code'] as String;
  stdout.writeln('${ok ? 'OK ' : 'REFUS'} $titre : $detail');
  return response;
}

String _resume(Map<String, dynamic> payload) {
  if (payload.containsKey('reference')) {
    return '${payload['reference']} (${payload['status']})';
  }
  if (payload.containsKey('status')) {
    return 'statut ${payload['status']}';
  }
  return 'lecture réussie';
}

Future<void> main() async {
  _socket = await Socket.connect('127.0.0.1', 4000);
  _lines = StreamIterator(
    utf8.decoder.bind(_socket).transform(const LineSplitter()),
  );

  stdout.writeln('--- Scénario : une demande d\'attestation de scolarité ---');

  final created = await _call(
    '1. L\'étudiant dépose sa demande',
    'requests.create',
    token: _etudiant,
    payload: {
      'request_type': 'ATTESTATION_SCOLARITE',
      'description': 'Attestation de scolarité pour un dossier de bourse',
    },
  );
  final id = (created['payload'] as Map<String, dynamic>)['id'] as int;

  await _call(
    '2. Le service Scolarité prend la demande en charge',
    'requests.transition',
    token: _scolarite,
    payload: {'id': id, 'to_status': 'IN_REVIEW'},
  );

  await _call(
    '3. Le service demande une pièce sans commentaire',
    'requests.transition',
    token: _scolarite,
    payload: {'id': id, 'to_status': 'NEEDS_INFO'},
  );

  await _call(
    '4. Le service demande une pièce, avec commentaire',
    'requests.transition',
    token: _scolarite,
    payload: {
      'id': id,
      'to_status': 'NEEDS_INFO',
      'comment': 'Merci de joindre votre carte étudiant',
    },
  );

  await _call(
    '5. L\'étudiant répond',
    'requests.respond',
    token: _etudiant,
    payload: {'id': id, 'comment': 'Carte étudiant jointe'},
  );

  await _call(
    '6. Le service approuve la demande',
    'requests.transition',
    token: _scolarite,
    payload: {'id': id, 'to_status': 'APPROVED'},
  );

  await _call(
    '7. L\'étudiant consulte sa demande',
    'requests.get',
    token: _etudiant,
    payload: {'id': id},
  );

  stdout.writeln('--- Contrôles de sécurité ---');

  await _call(
    '8. Le service Réclamations ne voit pas la demande',
    'requests.get',
    token: _reclamations,
    payload: {'id': id},
  );

  await _call(
    '9. Requête sans jeton',
    'requests.list_mine',
  );

  await _call(
    '10. L\'étudiant tente d\'approuver sa propre demande',
    'requests.transition',
    token: _etudiant,
    payload: {'id': id, 'to_status': 'REJECTED', 'comment': 'Tentative'},
  );

  await _socket.close();
}
