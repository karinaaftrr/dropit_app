import 'package:flutter/material.dart';
import 'config/app_theme.dart';
import 'screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DropItApp());
}

class DropItApp extends StatelessWidget {
  const DropItApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DropIT',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const SplashScreen(),
    );
  }
}
