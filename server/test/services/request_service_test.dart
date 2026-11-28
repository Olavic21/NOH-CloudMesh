import 'dart:io';

import 'package:noh_server/src/auth/auth_user.dart';
import 'package:noh_server/src/config.dart';
import 'package:noh_server/src/db/database.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/services/request_service.dart';
import 'package:noh_server/src/services/service_exception.dart';
import 'package:test/test.dart';

/// Exige une base migrée : database/schema.sql puis database/seed.sql.
void main() {
  final config = DatabaseConfig.fromEnvironment(Platform.environment);

  group('RequestService.create', () {
    late Database db;
    late RequestService service;
    late AuthUser student;
    late AuthUser agent;

    Future<int> countRequests(int studentId) async {
      final rows = await db.query(
        r'SELECT count(*) FROM requests WHERE student_id = $1',
        parameters: [studentId],
      );
      return rows.first[0] as int;
    }

    setUpAll(() async {
      db = await Database.open(config!);
      service = RequestService(db);

      final studentRow = await db.query(
        r"SELECT id FROM users WHERE username = 'etudiant_test'",
      );
      student = AuthUser(id: studentRow.first[0] as int, role: 'STUDENT');

      final agentRow = await db.query(
        r"SELECT id FROM users WHERE username = 'agent_scolarite'",
      );
      agent = AuthUser(
        id: agentRow.first[0] as int,
        role: 'AGENT',
        service: 'SCOLARITE',
      );
    });

    tearDownAll(() async {
      await db.close();
    });

    test('crée une demande SUBMITTED avec référence et historique', () async {
      final created = await service.create(
        actor: student,
        requestType: 'ATTESTATION_SCOLARITE',
        description: '  Besoin pour bourse  ',
      );

      expect(created.id, greaterThan(0));
      expect(created.reference, startsWith('DEM-'));
      expect(created.status, equals('SUBMITTED'));

      final stored = await db.query(
        r'SELECT service, description FROM requests WHERE id = $1',
        parameters: [created.id],
      );
      expect(stored.first[0], equals('SCOLARITE'));
      expect(stored.first[1], equals('Besoin pour bourse'));

      final history = await db.query(
        r'SELECT from_status, to_status FROM request_history WHERE request_id = $1',
        parameters: [created.id],
      );
      expect(history.length, equals(1));
      expect(history.first[0], isNull);
      expect(history.first[1], equals('SUBMITTED'));
    });

    test('type inconnu : BAD_REQUEST, aucune ligne créée', () async {
      final before = await countRequests(student.id);

      await expectLater(
        service.create(
          actor: student,
          requestType: 'INCONNU',
          description: 'Demande',
        ),
        throwsA(isA<ServiceException>()
            .having((e) => e.code, 'code', ErrorCode.badRequest)),
      );

      expect(await countRequests(student.id), equals(before));
    });

    test('description vide : BAD_REQUEST, aucune ligne créée', () async {
      final before = await countRequests(student.id);

      await expectLater(
        service.create(
          actor: student,
          requestType: 'RELEVE_NOTES',
          description: '   ',
        ),
        throwsA(isA<ServiceException>()
            .having((e) => e.code, 'code', ErrorCode.badRequest)),
      );

      expect(await countRequests(student.id), equals(before));
    });

    test('description trop longue : BAD_REQUEST', () async {
      await expectLater(
        service.create(
          actor: student,
          requestType: 'RELEVE_NOTES',
          description: 'x' * (RequestService.maxDescriptionLength + 1),
        ),
        throwsA(isA<ServiceException>()
            .having((e) => e.code, 'code', ErrorCode.badRequest)),
      );
    });

    test('un agent ne peut pas créer une demande : FORBIDDEN', () async {
      final before = await countRequests(student.id);

      await expectLater(
        service.create(
          actor: agent,
          requestType: 'RELEVE_NOTES',
          description: 'Demande',
        ),
        throwsA(isA<ServiceException>()
            .having((e) => e.code, 'code', ErrorCode.forbidden)),
      );

      expect(await countRequests(student.id), equals(before));
    });
  }, skip: config == null ? 'POSTGRES_* non configuré' : false);
}
