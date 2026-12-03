import 'dart:convert';
import 'package:dropit_app/main.dart';
import 'package:dropit_app/models/user.dart';
import 'package:dropit_app/screens/dashboard_screen.dart';
import 'package:dropit_app/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'DropItApp navigates from SplashScreen to LoginScreen when no token exists',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(const DropItApp());
      await tester.pumpAndSettle();

      expect(find.text('Masuk'), findsWidgets);
      expect(find.text('Username'), findsOneWidget);
      expect(find.text('Kata Sandi'), findsOneWidget);
    },
  );

  test('User.fromJson parses full profile fields including nested address', () {
    final user = User.fromJson({
      'id': 1,
      'username': 'emilys',
      'email': 'emily@example.com',
      'firstName': 'Emily',
      'lastName': 'Johnson',
      'image': '',
      'phone': '+62 812',
      'gender': 'female',
      'birthDate': '1996-05-30',
      'age': 28,
      'role': 'admin',
      'address': {
        'address': 'Jl. Merdeka 10',
        'city': 'Bandung',
        'state': 'Jawa Barat',
        'country': 'Indonesia',
      },
    });

    expect(user.fullName, 'Emily Johnson');
    expect(user.gender, 'female');
    expect(user.birthDate, '1996-05-30');
    expect(user.age, 28);
    expect(user.role, 'admin');
    expect(user.address, 'Jl. Merdeka 10, Bandung, Jawa Barat, Indonesia');
  });

  testWidgets('DashboardScreen displays simplified summary and navigates to ProfileScreen', (
    WidgetTester tester,
  ) async {
    final sampleUser = User(
      id: 7,
      username: 'budi_dev',
      email: 'budi@dropit.id',
      firstName: 'Budi',
      lastName: 'Santoso',
      image: '',
      phone: '08123456789',
      gender: 'male',
      birthDate: '2001-01-15',
      role: 'user',
      address: 'Jakarta',
    );

    SharedPreferences.setMockInitialValues({
      'access_token': 'local_token',
      'user_id': 7,
      'local_user': jsonEncode(sampleUser.toJson()),
    });

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(initialUser: sampleUser)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Halo, Budi!'), findsOneWidget);
    expect(find.text('Ringkasan Akun'), findsOneWidget);
    expect(find.text('Lihat & Kelola Profil'), findsOneWidget);
    expect(find.text('Katalog Produk'), findsOneWidget);

    await tester.tap(find.text('Lihat & Kelola Profil'));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Edit Profil'), findsOneWidget);
    expect(find.text('Ubah Sandi'), findsOneWidget);
    expect(find.text('Laki-laki'), findsOneWidget);
    expect(find.text('Jakarta'), findsOneWidget);
  });
}
