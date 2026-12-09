import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/activity_history.dart';
import '../../models/order.dart';
import '../../services/api_service.dart';
import '../../widgets/mola_network_image.dart';
import '../auth/login_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<Order> cartItems = [];
  List<ActivityHistory> histories = [];
  bool isLoading = true;
  bool isGuest = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      isLoading = true;
      isGuest = false;
      errorMessage = null;
    });

    final loggedIn = await ApiService.isLoggedIn();
    if (!loggedIn) {
      if (!mounted) return;
      setState(() {
        isGuest = true;
        isLoading = false;
      });
      return;
    }

    try {
      final results = await Future.wait([
        ApiService.getOrders(),
        ApiService.getHistories(),
      ]);
      if (!mounted) return;
      setState(() {
        cartItems = results[0] as List<Order>;
        histories = results[1] as List<ActivityHistory>;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final stillLoggedIn = await ApiService.isLoggedIn();
      setState(() {
        isGuest = !stillLoggedIn;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
        isLoading = false;
      });
    }
  }

  Future<void> _changeQuantity(Order order, int newQty) async {
    if (newQty < 1) return;
    try {
      final updated = await ApiService.updateOrderQuantity(order, newQty);
      if (!mounted) return;
      setState(() => cartItems = updated);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: kDangerColor,
        ),
      );
    }
  }

  Future<void> _removeItem(Order order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Item'),
        content: Text('Yakin ingin menghapus "${order.title}" dari keranjang?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: kDangerColor)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final updated = await ApiService.deleteOrder(order.id);
      if (!mounted) return;
      setState(() => cartItems = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item dihapus dari keranjang')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: kDangerColor,
        ),
      );
    }
  }

  Future<void> _clearCart() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kosongkan Keranjang'),
        content: const Text('Yakin ingin menghapus semua item dari keranjang?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Kosongkan',
              style: TextStyle(color: kDangerColor),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final updated = await ApiService.clearCart();
      if (!mounted) return;
      setState(() => cartItems = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keranjang berhasil dikosongkan')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: kDangerColor,
        ),
      );
    }
  }

  int _totalBelanja() {
    int total = 0;
    for (final item in cartItems) {
      total += item.totalHarga;
    }
    return total;
  }

  String _formatDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    if (isGuest) {
      return Scaffold(
        appBar: AppBar(title: const Text('Keranjang & Riwayat')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.shopping_cart_outlined,
                  size: 64,
                  color: kAccentColor,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Masuk untuk Melihat Keranjang',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Silakan masuk akun untuk mengelola keranjang belanja dan melihat riwayat aktivitasmu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                  },
                  child: const Text(
                    'Masuk',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Keranjang & Riwayat'),
          actions: [
            if (!isLoading && cartItems.isNotEmpty)
              IconButton(
                tooltip: 'Kosongkan Keranjang',
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: _clearCart,
              ),
          ],
          bottom: const TabBar(
            indicatorColor: kAccentColor,
            labelColor: kAccentColor,
            unselectedLabelColor: Colors.grey,
            tabs: [
              Tab(text: 'Keranjang'),
              Tab(text: 'Riwayat Aktivitas'),
            ],
          ),
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator(color: kAccentColor))
            : errorMessage != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _loadData,
                        child: const Text('Muat Ulang'),
                      ),
                    ],
                  ),
                ),
              )
            : TabBarView(
                children: [_buildCartTab(), _buildHistoriesTab()],
              ),
      ),
    );
  }

  Widget _buildCartTab() {
    if (cartItems.isEmpty) {
      return RefreshIndicator(
        color: kAccentColor,
        onRefresh: _loadData,
        child: ListView(
          children: const [
            SizedBox(height: 160),
            Center(
              child: Text(
                'Keranjang belanja masih kosong',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            color: kAccentColor,
            onRefresh: _loadData,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: cartItems.length,
              itemBuilder: (context, index) => _buildOrderCard(cartItems[index]),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          color: kCardColor,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Belanja',
                style: TextStyle(color: Colors.grey),
              ),
              Text(
                Order.formatRupiah(_totalBelanja()),
                style: const TextStyle(
                  color: kAccentColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHistoriesTab() {
    if (histories.isEmpty) {
      return RefreshIndicator(
        color: kAccentColor,
        onRefresh: _loadData,
        child: ListView(
          children: const [
            SizedBox(height: 160),
            Center(
              child: Text(
                'Belum ada riwayat aktivitas',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: kAccentColor,
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: histories.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = histories[index];
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.history, color: kAccentColor, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.activity.toUpperCase(),
                        style: const TextStyle(
                          color: kAccentColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.description,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      if (item.createdAt.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          _formatDate(item.createdAt),
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(Order order) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: kBgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: order.thumbnail.isNotEmpty
                    ? MolaNetworkImage(
                        url: order.thumbnail,
                        fit: BoxFit.contain,
                      )
                    : const Icon(Icons.shopping_bag_outlined),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      order.hargaText,
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    Text(
                      order.totalText,
                      style: const TextStyle(
                        color: kAccentColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: order.quantity > 1
                        ? () => _changeQuantity(order, order.quantity - 1)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline, size: 22),
                  ),
                  Text(
                    '${order.quantity}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    onPressed: () => _changeQuantity(order, order.quantity + 1),
                    icon: const Icon(
                      Icons.add_circle_outline,
                      size: 22,
                      color: kAccentColor,
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () => _removeItem(order),
                icon: const Icon(
                  Icons.delete_outline,
                  color: kDangerColor,
                  size: 18,
                ),
                label: const Text(
                  'Hapus',
                  style: TextStyle(color: kDangerColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
