import 'dart:convert';

import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/protocol/request.dart';
import 'package:noh_server/src/protocol/request_codec.dart';
import 'package:test/test.dart';

DecodeResult decode(String text) => decodeRequest(utf8.encode(text));

void expectFailure(
  DecodeResult result, {
  required int? id,
  required String code,
}) {
  expect(result, isA<DecodeFailure>());
  final failure = result as DecodeFailure;
  expect(failure.id, equals(id));
  expect(failure.code, equals(code));
}

void main() {
  group('decodeRequest', () {
    test('une requête valide est décodée', () {
      final result = decode('{"id":42,"type":"echo","payload":{"a":1}}');

      expect(result, isA<DecodedRequest>());
      final request = (result as DecodedRequest).request;
      expect(request.id, equals(42));
      expect(request.type, equals('echo'));
      expect(request.payload, equals({'a': 1}));
    });

    test('un payload absent devient un objet vide', () {
      final result = decode('{"id":1,"type":"echo"}');

      final request = (result as DecodedRequest).request;
      expect(request.payload, isEmpty);
    });

    test('les caractères accentués sont acceptés', () {
      final result =
          decode('{"id":1,"type":"echo","payload":{"nom":"Élodie"}}');

      final request = (result as DecodedRequest).request;
      expect(request.payload['nom'], equals('Élodie'));
    });

    test('id absent : BAD_REQUEST sans id', () {
      expectFailure(
        decode('{"type":"echo"}'),
        id: null,
        code: ErrorCode.badRequest,
      );
    });

    test('id sous forme de chaîne : BAD_REQUEST sans id', () {
      expectFailure(
        decode('{"id":"42","type":"echo"}'),
        id: null,
        code: ErrorCode.badRequest,
      );
    });

    test('type absent : BAD_REQUEST avec l\'id', () {
      expectFailure(
        decode('{"id":42}'),
        id: 42,
        code: ErrorCode.badRequest,
      );
    });

    test('type vide : BAD_REQUEST avec l\'id', () {
      expectFailure(
        decode('{"id":42,"type":""}'),
        id: 42,
        code: ErrorCode.badRequest,
      );
    });

    test('payload non objet : BAD_REQUEST avec l\'id', () {
      expectFailure(
        decode('{"id":42,"type":"echo","payload":"texte"}'),
        id: 42,
        code: ErrorCode.badRequest,
      );
    });

    test('JSON tronqué : BAD_REQUEST sans id', () {
      expectFailure(
        decode('{"id":42,"type":'),
        id: null,
        code: ErrorCode.badRequest,
      );
    });

    test('racine tableau : BAD_REQUEST sans id', () {
      expectFailure(
        decode('[1,2,3]'),
        id: null,
        code: ErrorCode.badRequest,
      );
    });

    test('octets UTF-8 invalides : BAD_REQUEST sans id', () {
      expectFailure(
        decodeRequest([0xff, 0xfe]),
        id: null,
        code: ErrorCode.badRequest,
      );
    });
  });
}
