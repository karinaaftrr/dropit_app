import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/user.dart';
import '../../services/api_service.dart';
import '../admin/admin_dashboard_view.dart';
import '../orders/order_history_screen.dart';
import '../products/product_list_screen.dart';
import '../profile/profile_screen.dart';

class DashboardScreen extends StatefulWidget {
  final User? initialUser;

  const DashboardScreen({super.key, this.initialUser});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final ValueNotifier<int> _catalogRefreshTrigger = ValueNotifier<int>(0);
  bool _previewStorefront = false;

  @override
  void initState() {
    super.initState();
    final user = widget.initialUser;
    if (user != null && !user.isAdmin) {
      ApiService.upsertTrackedUser(user, incrementLogin: false);
    }
  }

  @override
  void dispose() {
    _catalogRefreshTrigger.dispose();
    super.dispose();
  }

  void _openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  void _openCart() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.initialUser;
    final greetingName = user?.firstName.isNotEmpty == true
        ? user!.firstName
        : (user?.username.isNotEmpty == true ? user!.username : user?.email);
    final isAdmin = user?.isAdmin == true;

    if (isAdmin && !_previewStorefront) {
      return AdminDashboardView(
        user: user!,
        catalogRefreshTrigger: _catalogRefreshTrigger,
        onPreviewStorefront: () => setState(() => _previewStorefront = true),
        onOpenProfile: _openProfile,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'DropIT',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text(
                '.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: kAccentColor,
                ),
              ),
              if (isAdmin) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: kAccentColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: kAccentColor.withValues(alpha: 0.5),
                    ),
                  ),
                  child: const Text(
                    'TOKO',
                    style: TextStyle(
                      color: kAccentColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.admin_panel_settings_outlined),
              tooltip: 'Kembali ke Panel Admin',
              onPressed: () {
                setState(() => _previewStorefront = false);
              },
            ),
          IconButton(
            icon: const Icon(Icons.shopping_cart_outlined),
            tooltip: 'Keranjang',
            onPressed: _openCart,
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profil',
            onPressed: _openProfile,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              greetingName == null || greetingName.isEmpty
                  ? 'Halo!'
                  : 'Halo, $greetingName!',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              'Mau cari produk apa hari ini?',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          Expanded(
            child: ProductListScreen(
              embedded: true,
              refreshTrigger: _catalogRefreshTrigger,
            ),
          ),
        ],
      ),
    );
  }
}
