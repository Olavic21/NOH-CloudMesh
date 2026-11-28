import 'dart:convert';

import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/protocol/request.dart';

/// Décode une ligne reçue. Ne lève jamais d'exception.
DecodeResult decodeRequest(List<int> line) {
  final Object? json;
  try {
    json = jsonDecode(utf8.decode(line));
  } on FormatException {
    return const DecodeFailure(
      code: ErrorCode.badRequest,
      message: 'JSON invalide',
    );
  }

  if (json is! Map<String, Object?>) {
    return const DecodeFailure(
      code: ErrorCode.badRequest,
      message: 'Une requête doit être un objet JSON',
    );
  }

  final id = json['id'];
  if (id is! int) {
    return const DecodeFailure(
      code: ErrorCode.badRequest,
      message: 'Champ « id » entier obligatoire',
    );
  }

  final type = json['type'];
  if (type is! String || type.isEmpty) {
    return DecodeFailure(
      id: id,
      code: ErrorCode.badRequest,
      message: 'Champ « type » obligatoire',
    );
  }

  final rawPayload = json['payload'];
  if (rawPayload != null && rawPayload is! Map<String, Object?>) {
    return DecodeFailure(
      id: id,
      code: ErrorCode.badRequest,
      message: 'Champ « payload » doit être un objet',
    );
  }

  final token = json['token'];
  if (token != null && token is! String) {
    return DecodeFailure(
      id: id,
      code: ErrorCode.badRequest,
      message: 'Champ « token » doit être une chaîne',
    );
  }

  return DecodedRequest(
    Request(
      id: id,
      type: type,
      payload: (rawPayload as Map<String, Object?>?) ?? const {},
      token: token as String?,
    ),
  );
}
