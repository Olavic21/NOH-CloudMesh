import 'dart:io';

import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/config.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/services/request_service.dart';
import 'package:noh_server/src/services/request_status_service.dart';
import 'package:noh_server/src/services/service_exception.dart';
import 'package:test/test.dart';

final _config = DatabaseConfig.fromEnvironment(Platform.environment);

Future<int> _userId(Database db, String username) async {
  final result = await db.query(
    'SELECT id FROM users WHERE username = \$1',
    parameters: [username],
  );
  return result.first[0] as int;
}

Matcher _serviceError(String code) => throwsA(
      isA<ServiceException>().having((e) => e.code, 'code', code),
    );

void main() {
  group(
    'RequestStatusService',
    () {
      late Database db;
      late RequestStatusService statuses;
      late AuthUser student;
      late AuthUser scolarite;
      late AuthUser reclamations;
      final createdIds = <int>[];

      Future<int> newRequest() async {
        final created = await RequestService(db).create(
          actor: student,
          requestType: 'ATTESTATION_SCOLARITE',
          description: 'Test de statut',
        );
        final id = created.toPayload()['id'] as int;
        createdIds.add(id);
        return id;
      }

      setUpAll(() async {
        db = await Database.open(_config!);
        statuses = RequestStatusService(db);
        student = AuthUser(
          id: await _userId(db, 'etudiant_test'),
          role: 'STUDENT',
        );
        scolarite = AuthUser(
          id: await _userId(db, 'agent_scolarite'),
          role: 'AGENT',
          service: 'SCOLARITE',
        );
        reclamations = AuthUser(
          id: await _userId(db, 'agent_reclamations'),
          role: 'AGENT',
          service: 'RECLAMATIONS',
        );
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

      test('chemin nominal : statut mis à jour et historique écrit', () async {
        final id = await newRequest();

        await statuses.transition(
          actor: scolarite,
          requestId: id,
          toStatus: 'IN_REVIEW',
        );
        final result = await statuses.transition(
          actor: scolarite,
          requestId: id,
          toStatus: 'APPROVED',
        );
        expect(result['status'], equals('APPROVED'));

        final history = await db.query(
          'SELECT from_status, to_status FROM request_history '
          'WHERE request_id = \$1 ORDER BY id',
          parameters: [id],
        );
        expect(
          [
            for (final row in history) [row[0], row[1]]
          ],
          equals([
            [null, 'SUBMITTED'],
            ['SUBMITTED', 'IN_REVIEW'],
            ['IN_REVIEW', 'APPROVED'],
          ]),
        );
      });

      test(
          'transition interdite depuis un statut terminal : INVALID_TRANSITION',
          () async {
        final id = await newRequest();
        await statuses.transition(
          actor: scolarite,
          requestId: id,
          toStatus: 'IN_REVIEW',
        );
        await statuses.transition(
          actor: scolarite,
          requestId: id,
          toStatus: 'APPROVED',
        );

        await expectLater(
          statuses.transition(
            actor: scolarite,
            requestId: id,
            toStatus: 'IN_REVIEW',
          ),
          _serviceError(ErrorCode.invalidTransition),
        );
      });

      test('NEEDS_INFO sans commentaire : BAD_REQUEST, statut inchangé',
          () async {
        final id = await newRequest();
        await statuses.transition(
          actor: scolarite,
          requestId: id,
          toStatus: 'IN_REVIEW',
        );

        await expectLater(
          statuses.transition(
            actor: scolarite,
            requestId: id,
            toStatus: 'NEEDS_INFO',
            comment: '   ',
          ),
          _serviceError(ErrorCode.badRequest),
        );

        final row = await db.query(
          'SELECT status FROM requests WHERE id = \$1',
          parameters: [id],
        );
        expect(row.first[0], equals('IN_REVIEW'));
      });

      test('un agent d\'un autre service : NOT_FOUND', () async {
        final id = await newRequest();

        await expectLater(
          statuses.transition(
            actor: reclamations,
            requestId: id,
            toStatus: 'IN_REVIEW',
          ),
          _serviceError(ErrorCode.notFound),
        );
      });

      test('un étudiant ne peut pas changer de statut : FORBIDDEN', () async {
        final id = await newRequest();

        await expectLater(
          statuses.transition(
            actor: student,
            requestId: id,
            toStatus: 'IN_REVIEW',
          ),
          _serviceError(ErrorCode.forbidden),
        );
      });
    },
    skip: _config == null ? 'POSTGRES_* non définies' : null,
  );
}
