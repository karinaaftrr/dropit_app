import 'package:flutter/material.dart';
import '../../main.dart';
import '../../models/order.dart';
import '../../services/api_service.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<Order> orders = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() => isLoading = true);
    try {
      final result = await ApiService.getOrders();
      if (!mounted) return;
      setState(() {
        orders = List.from(result);
        isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _changeQuantity(Order order, int newQty) async {
    if (newQty < 1) return;

    try {
      final updated = await ApiService.updateOrderQuantity(order, newQty);
      if (!mounted) return;
      setState(() {
        final index = orders.indexWhere((o) => o.id == order.id);
        if (index != -1) orders[index] = updated;
      });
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

  Future<void> _cancelOrder(Order order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pesanan'),
        content: Text('Yakin ingin menghapus "${order.title}" dari riwayat?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Batalkan',
              style: TextStyle(color: kDangerColor),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ApiService.deleteOrder(order.id);
      if (!mounted) return;
      setState(() => orders.removeWhere((o) => o.id == order.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pesanan dibatalkan')),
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
    for (var item in orders) {
      total += item.totalHarga;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Pembelian')),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: kAccentColor))
          : orders.isEmpty
          ? const Center(
              child: Text(
                'Belum ada riwayat pembelian',
                style: TextStyle(color: Colors.grey),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return _buildOrderCard(order);
                    },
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
                    ? Image.network(
                        order.thumbnail,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.image_not_supported),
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
                onPressed: () => _cancelOrder(order),
                icon: const Icon(
                  Icons.delete_outline,
                  color: kDangerColor,
                  size: 18,
                ),
                label: const Text(
                  'Batalkan',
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
