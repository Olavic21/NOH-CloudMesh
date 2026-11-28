import 'dart:convert';
import 'dart:io';
import 'dart:async';

import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/auth/authenticator.dart';
import 'package:noh_server/src/config.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/dispatch/routes.dart';
import 'package:noh_server/src/net/server.dart';
import 'package:test/test.dart';

final _config = DatabaseConfig.fromEnvironment(Platform.environment);

const _tokenEtudiant = 'jeton-etudiant';
const _tokenScolarite = 'jeton-scolarite';
const _tokenReclamations = 'jeton-reclamations';

final class _TokenAuthenticator implements Authenticator {
  _TokenAuthenticator(this._users);

  final Map<String, AuthUser> _users;

  @override
  Future<AuthUser?> userForToken(String token) async => _users[token];
}

/// Client TCP minimal : une requête, puis la réponse suivante.
class _Client {
  _Client(Socket socket)
      : _socket = socket,
        _lines = StreamIterator(
          utf8.decoder.bind(socket).transform(const LineSplitter()),
        );
  final Socket _socket;
  final StreamIterator<String> _lines;
  int _nextId = 1;

  Future<Map<String, dynamic>> call(
    String type, {
    String? token,
    Map<String, Object?> payload = const {},
  }) async {
    final id = _nextId++;
    final request = <String, Object?>{
      'id': id,
      'type': type,
      'payload': payload,
    };
    if (token != null) {
      request['token'] = token;
    }

    _socket.write('${jsonEncode(request)}\n');
    await _socket.flush();

    expect(await _lines.moveNext(), isTrue, reason: 'connexion fermée');
    final response = jsonDecode(_lines.current) as Map<String, dynamic>;
    expect(response['id'], equals(id));
    return response;
  }

  Future<void> close() => _socket.close();
}

String? _errorCode(Map<String, dynamic> response) =>
    (response['error'] as Map<String, dynamic>?)?['code'] as String?;

Map<String, dynamic> _payload(Map<String, dynamic> response) =>
    response['payload'] as Map<String, dynamic>;

Future<int> _userId(Database db, String username) async {
  final result = await db.query(
    'SELECT id FROM users WHERE username = \$1',
    parameters: [username],
  );
  return result.first[0] as int;
}

void main() {
  group(
    'Flux de demande via TCP',
    () {
      late Database db;
      late ServerSocket server;
      late _Client client;
      final createdIds = <int>[];

      setUpAll(() async {
        db = await Database.open(_config!);
      });

      tearDownAll(() async {
        for (final id in createdIds) {
          await db.query(
            'DELETE FROM requests WHERE id = \$1',
            parameters: [id],
          );
        }
        await db.close();
      });

      Future<void> startWithAuth() async {
        final authenticator = _TokenAuthenticator({
          _tokenEtudiant: AuthUser(
            id: await _userId(db, 'etudiant_test'),
            role: 'STUDENT',
          ),
          _tokenScolarite: AuthUser(
            id: await _userId(db, 'agent_scolarite'),
            role: 'AGENT',
            service: 'SCOLARITE',
          ),
          _tokenReclamations: AuthUser(
            id: await _userId(db, 'agent_reclamations'),
            role: 'AGENT',
            service: 'RECLAMATIONS',
          ),
        });

        server = await startServer(
          router: buildRouter(authenticator: authenticator, database: db),
          port: 0,
        );
        client = _Client(await Socket.connect('127.0.0.1', server.port));
      }

      tearDown(() async {
        await client.close();
        await server.close();
      });

      Future<int> submit() async {
        final created = await client.call(
          'requests.create',
          token: _tokenEtudiant,
          payload: {
            'request_type': 'ATTESTATION_SCOLARITE',
            'description': 'Attestation de scolarité pour un dossier de bourse',
          },
        );
        expect(created['ok'], isTrue);
        final id = _payload(created)['id'] as int;
        createdIds.add(id);
        return id;
      }

      test('soumission, demande d\'information, réponse, décision', () async {
        await startWithAuth();
        final id = await submit();

        final inReview = await client.call(
          'requests.transition',
          token: _tokenScolarite,
          payload: {'id': id, 'to_status': 'IN_REVIEW'},
        );
        expect(_payload(inReview)['status'], equals('IN_REVIEW'));

        final noComment = await client.call(
          'requests.transition',
          token: _tokenScolarite,
          payload: {'id': id, 'to_status': 'NEEDS_INFO'},
        );
        expect(_errorCode(noComment), equals('BAD_REQUEST'));

        final needsInfo = await client.call(
          'requests.transition',
          token: _tokenScolarite,
          payload: {
            'id': id,
            'to_status': 'NEEDS_INFO',
            'comment': 'Merci de joindre votre carte étudiant',
          },
        );
        expect(_payload(needsInfo)['status'], equals('NEEDS_INFO'));

        final studentDecides = await client.call(
          'requests.transition',
          token: _tokenEtudiant,
          payload: {'id': id, 'to_status': 'APPROVED'},
        );
        expect(_errorCode(studentDecides), equals('FORBIDDEN'));

        final responded = await client.call(
          'requests.respond',
          token: _tokenEtudiant,
          payload: {'id': id, 'comment': 'Carte étudiant jointe'},
        );
        expect(_payload(responded)['status'], equals('IN_REVIEW'));

        final approved = await client.call(
          'requests.transition',
          token: _tokenScolarite,
          payload: {'id': id, 'to_status': 'APPROVED'},
        );
        expect(_payload(approved)['status'], equals('APPROVED'));

        final fetched = await client.call(
          'requests.get',
          token: _tokenEtudiant,
          payload: {'id': id},
        );
        expect(
          (_payload(fetched)['request'] as Map)['status'],
          equals('APPROVED'),
        );

        final afterTerminal = await client.call(
          'requests.transition',
          token: _tokenScolarite,
          payload: {'id': id, 'to_status': 'IN_REVIEW'},
        );
        expect(_errorCode(afterTerminal), equals('INVALID_TRANSITION'));

        final history = await db.query(
          'SELECT to_status FROM request_history '
          'WHERE request_id = \$1 ORDER BY id',
          parameters: [id],
        );
        expect(
          [for (final row in history) row[0]],
          equals([
            'SUBMITTED',
            'IN_REVIEW',
            'NEEDS_INFO',
            'IN_REVIEW',
            'APPROVED',
          ]),
        );
      });

      test('sans jeton ou avec un jeton inconnu : refus', () async {
        await startWithAuth();

        final noToken = await client.call('requests.list_mine');
        expect(_errorCode(noToken), equals('AUTH_REQUIRED'));

        final badToken = await client.call(
          'requests.list_mine',
          token: 'inconnu',
        );
        expect(_errorCode(badToken), equals('AUTH_INVALID'));
      });

      test('un agent d\'un autre service ne voit pas la demande', () async {
        await startWithAuth();
        final id = await submit();

        final hidden = await client.call(
          'requests.get',
          token: _tokenReclamations,
          payload: {'id': id},
        );
        expect(_errorCode(hidden), equals('NOT_FOUND'));

        final list = await client.call(
          'requests.list_service',
          token: _tokenReclamations,
        );
        final ids = [
          for (final item in _payload(list)['requests'] as List)
            (item as Map)['id'],
        ];
        expect(ids, isNot(contains(id)));
      });
    },
    skip: _config == null ? 'POSTGRES_* non définies' : null,
  );
}
