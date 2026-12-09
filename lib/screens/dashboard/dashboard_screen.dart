import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/user.dart';
import '../admin/admin_categories_screen.dart';
import '../admin/admin_products_screen.dart';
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

  Future<void> _openAdminProducts() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AdminProductsScreen()),
    );
    if (changed == true && mounted) {
      _catalogRefreshTrigger.value++;
    }
  }

  Future<void> _openAdminCategories() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AdminCategoriesScreen()),
    );
    if (changed == true && mounted) {
      _catalogRefreshTrigger.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.initialUser;
    final greetingName = user?.firstName.isNotEmpty == true
        ? user!.firstName
        : (user?.username.isNotEmpty == true ? user!.username : user?.email);
    final isAdmin = user?.isAdmin == true;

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
            child: Row(
              children: [
                Flexible(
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
                if (isAdmin) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: kAccentColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: kAccentColor.withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Text(
                      'ADMIN',
                      style: TextStyle(
                        color: kAccentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              'Mau cari produk apa hari ini?',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          if (isAdmin)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _openAdminProducts,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kAccentColor,
                        side: BorderSide(
                          color: kAccentColor.withValues(alpha: 0.6),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.inventory_2_outlined, size: 18),
                      label: const Text('Kelola Produk'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _openAdminCategories,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kAccentColor,
                        side: BorderSide(
                          color: kAccentColor.withValues(alpha: 0.6),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.category_outlined, size: 18),
                      label: const Text('Kelola Kategori'),
                    ),
                  ),
                ],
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
