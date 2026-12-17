import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/splascreen/splash_screen.dart';

const kBgColor = Color(0xFF0D0F14);
const kCardColor = Color(0xFF171A23);
const kAccentColor = Color(0xFFB8FF3B);
const kDangerColor = Color(0xFFFF4757);

void main() {
  runApp(const DropItApp());
}

class DropItApp extends StatelessWidget {
  const DropItApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData.dark(useMaterial3: true);

    return MaterialApp(
      title: 'DropIT',
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        scaffoldBackgroundColor: kBgColor,
        colorScheme: const ColorScheme.dark(
          primary: kAccentColor,
          surface: kCardColor,
          error: kDangerColor,
        ),
        textTheme: GoogleFonts.poppinsTextTheme(baseTheme.textTheme),
        appBarTheme: const AppBarTheme(
          backgroundColor: kBgColor,
          elevation: 0,
        ),
        actionIconTheme: ActionIconThemeData(
          backButtonIconBuilder: (BuildContext context) =>
              const Icon(Icons.arrow_back_ios_new, size: 20),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kCardColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kAccentColor,
            foregroundColor: kBgColor,
            minimumSize: const Size(double.infinity, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
