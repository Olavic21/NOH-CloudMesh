import 'dart:convert';

/// Réponse de succès, sans LF final (ajouté par la connexion).
String encodeOk({required int id, Map<String, Object?> payload = const {}}) {
  return jsonEncode({'id': id, 'ok': true, 'payload': payload});
}

/// Réponse d'erreur. [id] vaut null si la requête n'a pas pu être lue.
/// [message] est destiné à l'utilisateur : aucun détail interne.
String encodeError({
  int? id,
  required String code,
  required String message,
}) {
  return jsonEncode({
    'id': id,
    'ok': false,
    'error': {'code': code, 'message': message},
  });
}
