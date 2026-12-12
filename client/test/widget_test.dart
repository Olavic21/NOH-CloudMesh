import 'package:flutter_test/flutter_test.dart';

import 'package:client/main.dart';

void main() {
  testWidgets('Login screen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    // L'écran de connexion est affiché au démarrage
    expect(find.text('N.O.H. CloudMesh - Connexion'), findsOneWidget);
    expect(find.text('Nom d\'utilisateur'), findsWidgets);
    expect(find.text('Mot de passe'), findsOneWidget);
  });
}
