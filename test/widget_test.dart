import 'package:dropit_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('DropItApp navigates from SplashScreen to LoginScreen when no token exists', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const DropItApp());
    await tester.pumpAndSettle();

    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Kata Sandi'), findsOneWidget);
  });
}
