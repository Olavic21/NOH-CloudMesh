import 'dart:convert';

import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/protocol/response.dart';
import 'package:test/test.dart';

void main() {
  group('réponses', () {
    test('réponse de succès conforme à v1', () {
      final line = encodeOk(id: 42, payload: {'x': 1});

      expect(
        jsonDecode(line),
        equals({
          'id': 42,
          'ok': true,
          'payload': {'x': 1}
        }),
      );
    });

    test('réponse d\'erreur sans id', () {
      final line = encodeError(
        code: ErrorCode.badRequest,
        message: 'Requête invalide',
      );

      expect(
        jsonDecode(line),
        equals({
          'id': null,
          'ok': false,
          'error': {'code': 'BAD_REQUEST', 'message': 'Requête invalide'},
        }),
      );
    });

    test('une réponse ne contient jamais de saut de ligne brut', () {
      final line = encodeOk(id: 1, payload: {'texte': 'ligne 1\nligne 2'});

      expect(line.contains('\n'), isFalse);
      expect(line.contains('\r'), isFalse);
    });
  });
}
