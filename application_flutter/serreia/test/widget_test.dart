
import 'package:flutter_test/flutter_test.dart';
import '../lib/main.dart';

void main() {
  testWidgets('Serre IA démarre correctement', (WidgetTester tester) async {
    await tester.pumpWidget(const SerreIAApp());

    // Vérifier le titre
    expect(find.text('Serre IA'), findsOneWidget);

    // Vérifier la navigation
    expect(find.text('Accueil'), findsOneWidget);
    expect(find.text('Chat IA'), findsOneWidget);
    expect(find.text('Voix'), findsOneWidget);
    expect(find.text('Décisions'), findsOneWidget);
  });
}
