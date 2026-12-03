import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/user.dart';
import '../products/product_list_screen.dart';
import '../profile/profile_screen.dart';

class DashboardScreen extends StatelessWidget {
  final User? initialUser;

  const DashboardScreen({super.key, this.initialUser});

  void _openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final greetingName = initialUser?.firstName.isNotEmpty == true
        ? initialUser!.firstName
        : initialUser?.username;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Text('DropIT', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(
              '.',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: kAccentColor,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profil',
            onPressed: () => _openProfile(context),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              greetingName == null ? 'Halo!' : 'Halo, $greetingName!',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              'Mau cari produk apa hari ini?',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          const Expanded(child: ProductListScreen(embedded: true)),
        ],
      ),
    );
  }
}
