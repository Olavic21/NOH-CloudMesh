/// Transitions de statut autorisées pour une demande.
abstract final class StatusTransition {
  static const _allowed = <String, Set<String>>{
    'SUBMITTED': {'IN_REVIEW'},
    'IN_REVIEW': {'NEEDS_INFO', 'APPROVED', 'REJECTED'},
    'NEEDS_INFO': {'IN_REVIEW'},
    'APPROVED': <String>{},
    'REJECTED': <String>{},
  };

  static const _commentRequired = {'NEEDS_INFO', 'REJECTED'};

  static Set<String> get knownStatuses => _allowed.keys.toSet();

  static bool isAllowed(String from, String to) =>
      _allowed[from]?.contains(to) ?? false;

  static bool requiresComment(String to) => _commentRequired.contains(to);
}
