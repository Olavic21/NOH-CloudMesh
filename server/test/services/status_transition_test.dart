import 'package:noh_server/src/services/status_transition.dart';
import 'package:test/test.dart';

void main() {
  test('le chemin nominal est autorisé', () {
    expect(StatusTransition.isAllowed('SUBMITTED', 'IN_REVIEW'), isTrue);
    expect(StatusTransition.isAllowed('IN_REVIEW', 'APPROVED'), isTrue);
    expect(StatusTransition.isAllowed('IN_REVIEW', 'NEEDS_INFO'), isTrue);
    expect(StatusTransition.isAllowed('NEEDS_INFO', 'IN_REVIEW'), isTrue);
  });

  test('les statuts terminaux ne bougent plus', () {
    for (final to in StatusTransition.knownStatuses) {
      expect(StatusTransition.isAllowed('APPROVED', to), isFalse);
      expect(StatusTransition.isAllowed('REJECTED', to), isFalse);
    }
  });

  test('un commentaire est requis pour NEEDS_INFO et REJECTED seulement', () {
    expect(StatusTransition.requiresComment('NEEDS_INFO'), isTrue);
    expect(StatusTransition.requiresComment('REJECTED'), isTrue);
    expect(StatusTransition.requiresComment('IN_REVIEW'), isFalse);
    expect(StatusTransition.requiresComment('APPROVED'), isFalse);
  });
}
