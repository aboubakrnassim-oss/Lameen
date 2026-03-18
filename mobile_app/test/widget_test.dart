// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/main.dart';
import 'package:mobile_app/welcome_screen.dart';

void main() {
  testWidgets('WelcomeScreen shows language choices', (WidgetTester tester) async {
    // Build the app with WelcomeScreen as start screen
    await tester.pumpWidget(const MyApp(startScreen: WelcomeScreen()));

    // On doit voir le titre de l'app
    expect(find.text('Lameen App'), findsOneWidget);

    // On doit voir les deux boutons de choix de langue
    expect(find.text('Français'), findsOneWidget);
    expect(find.text('الدارجة / العربية'), findsOneWidget);
  });
}
