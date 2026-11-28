/// Codes d'erreur du protocole v1 (docs/protocole.md, section 7.2).
/// Les codes ajoutés plus tard (FORBIDDEN, INVALID_TRANSITION) doivent
/// d'abord être ajoutés à docs/protocole.md, dans une PR relue par les trois membres.
abstract final class ErrorCode {
  static const badRequest = 'BAD_REQUEST';
  static const unknownType = 'UNKNOWN_TYPE';
  static const authInvalid = 'AUTH_INVALID';
  static const authRequired = 'AUTH_REQUIRED';
  static const conflict = 'CONFLICT';
  static const notFound = 'NOT_FOUND';
  static const frameTooLarge = 'FRAME_TOO_LARGE';
  static const internal = 'INTERNAL';
}
