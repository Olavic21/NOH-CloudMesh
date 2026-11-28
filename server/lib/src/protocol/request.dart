/// Requête validée, conforme au protocole v1 : {id, type, payload}.
class Request {
  const Request({
    required this.id,
    required this.type,
    required this.payload,
  });

  final int id;
  final String type;
  final Map<String, Object?> payload;
}

/// Résultat du décodage d'une ligne reçue.
sealed class DecodeResult {
  const DecodeResult();
}

final class DecodedRequest extends DecodeResult {
  const DecodedRequest(this.request);

  final Request request;
}

/// Ligne rejetée. [id] est renseigné seulement s'il a pu être lu.
final class DecodeFailure extends DecodeResult {
  const DecodeFailure({
    this.id,
    required this.code,
    required this.message,
  });

  final int? id;
  final String code;
  final String message;
}
