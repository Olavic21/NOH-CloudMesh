/// Codes d'erreur du protocole v1 (docs/protocole.md, section 7.2).
/// FORBIDDEN n'est pas encore dans docs/protocole.md : il doit y être
/// ajouté par une PR relue par les trois membres (règle R5).
abstract final class ErrorCode {
  static const badRequest = 'BAD_REQUEST';
  static const unknownType = 'UNKNOWN_TYPE';
  static const authInvalid = 'AUTH_INVALID';
  static const authRequired = 'AUTH_REQUIRED';
  static const forbidden = 'FORBIDDEN';
  static const conflict = 'CONFLICT';
  static const notFound = 'NOT_FOUND';
  static const frameTooLarge = 'FRAME_TOO_LARGE';
  static const internal = 'INTERNAL';
}
