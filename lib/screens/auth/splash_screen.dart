import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/api_service.dart';
import '../dashboard/dashboard_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _showOnboarding = false;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _checkSession() async {
    final token = await ApiService.getToken();

    if (token == null || token.isEmpty) {
      if (!mounted) return;
      setState(() => _showOnboarding = true);
      return;
    }

    try {
      final user = await ApiService.getProfile();
      _goTo(DashboardScreen(initialUser: user));
    } catch (_) {
      await ApiService.logout();
      _goTo(const LoginScreen());
    }
  }

  void _goTo(Widget page) {
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    if (!_showOnboarding) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: kAccentColor)),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: [
                  _buildPage(
                    icon: Icons.shopping_bag_outlined,
                    title: 'Belanja Lebih Mudah',
                    description: 'Temukan produk pilihan, lihat detail lengkap, dan lakukan pembelian dalam satu aplikasi.',
                  ),
                  _buildPage(
                    icon: Icons.local_mall_outlined,
                    title: 'Pantau Pesananmu',
                    description: 'Kelola profil, riwayat pembelian, dan pesananmu dengan cepat dan tetap teratur.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      2,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == index ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _currentPage == index
                              ? kAccentColor
                              : kCardColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  ElevatedButton(
                    onPressed: () {
                      if (_currentPage == 0) {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                        );
                      } else {
                        _goTo(const LoginScreen());
                      }
                    },
                    child: Text(
                      _currentPage == 0 ? 'Selanjutnya' : 'Mulai',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (_currentPage == 0) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => _goTo(const LoginScreen()),
                      child: const Text(
                        'Lewati',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(36),
              border: Border.all(color: kAccentColor.withValues(alpha: 0.35)),
            ),
            child: Icon(icon, size: 76, color: kAccentColor),
          ),
          const SizedBox(height: 38),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text(
                'DropIT',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
              ),
              Text(
                '.',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: kAccentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.grey,
              height: 1.6,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
