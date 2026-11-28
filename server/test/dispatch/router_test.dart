import 'dart:convert';

import 'package:noh_server/src/dispatch/router.dart';
import 'package:noh_server/src/dispatch/routes.dart';
import 'package:noh_server/src/protocol/request.dart';
import 'package:test/test.dart';

void main() {
  group('Router', () {
    test('echo renvoie le payload', () async {
      final line = await buildRouter().dispatch(
        const Request(id: 7, type: 'echo', payload: {'a': 1}),
      );

      expect(
        jsonDecode(line),
        equals({
          'id': 7,
          'ok': true,
          'payload': {'a': 1}
        }),
      );
    });

    test('type inconnu : UNKNOWN_TYPE', () async {
      final line = await buildRouter().dispatch(
        const Request(id: 7, type: 'inconnu', payload: {}),
      );

      final json = jsonDecode(line) as Map<String, dynamic>;
      expect(json['id'], equals(7));
      expect(json['ok'], isFalse);
      expect((json['error'] as Map)['code'], equals('UNKNOWN_TYPE'));
    });

    test('exception d\'un handler : INTERNAL, sans détail interne', () async {
      final router = Router()
        ..register('boom', (request) async {
          throw StateError('SELECT secret FROM users');
        });

      final line = await router.dispatch(
        const Request(id: 1, type: 'boom', payload: {}),
      );

      expect(line.contains('SELECT'), isFalse);
      expect(line.contains('secret'), isFalse);
      final error = (jsonDecode(line) as Map)['error'] as Map;
      expect(error['code'], equals('INTERNAL'));
    });
  });
}
