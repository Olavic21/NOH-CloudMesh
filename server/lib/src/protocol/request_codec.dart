import 'dart:convert';

import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/protocol/request.dart';

/// Transforme une ligne reçue (sans LF) en requête validée, ou en erreur.
/// Ne lève jamais d'exception : toute anomalie devient un [DecodeFailure].
DecodeResult decodeRequest(List<int> line) {
  final String text;
  try {
    text = utf8.decode(line);
  } on FormatException {
    return const DecodeFailure(
      code: ErrorCode.badRequest,
      message: 'Encodage UTF-8 invalide',
    );
  }

  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    return const DecodeFailure(
      code: ErrorCode.badRequest,
      message: 'JSON invalide',
    );
  }

  if (json is! Map<String, Object?>) {
    return const DecodeFailure(
      code: ErrorCode.badRequest,
      message: 'Le message doit être un objet JSON',
    );
  }

  final rawId = json['id'];
  if (rawId is! int) {
    return const DecodeFailure(
      code: ErrorCode.badRequest,
      message: 'Champ id manquant ou invalide',
    );
  }
  final id = rawId;

  final type = json['type'];
  if (type is! String || type.isEmpty) {
    return DecodeFailure(
      id: id,
      code: ErrorCode.badRequest,
      message: 'Champ type manquant ou invalide',
    );
  }

  final rawPayload = json['payload'];
  final Map<String, Object?> payload;
  if (rawPayload == null) {
    payload = const {};
  } else if (rawPayload is Map<String, Object?>) {
    payload = rawPayload;
  } else {
    return DecodeFailure(
      id: id,
      code: ErrorCode.badRequest,
      message: 'Champ payload invalide',
    );
  }

  return DecodedRequest(Request(id: id, type: type, payload: payload));
}
