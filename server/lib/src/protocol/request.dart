/// Requête décodée, protocole v1 (docs/protocole.md).
final class Request {
  const Request({
    required this.id,
    required this.type,
    this.payload = const {},
    this.token,
  });

  final int id;
  final String type;
  final Map<String, Object?> payload;

  /// Jeton de session. Absent pour auth.login.
  final String? token;
}

/// Résultat du décodage d'une ligne reçue.
sealed class DecodeResult {
  const DecodeResult();
}

final class DecodedRequest extends DecodeResult {
  const DecodedRequest(this.request);

  final Request request;
}

final class DecodeFailure extends DecodeResult {
  const DecodeFailure({this.id, required this.code, required this.message});

  final int? id;
  final String code;
  final String message;
}
