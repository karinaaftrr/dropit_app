import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../models/activity_history.dart';
import '../../../models/order.dart';
import '../../../models/purchase_transaction.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';
import '../../auth/login_screen.dart';
import 'checkout_screen.dart';
import 'purchase_detail_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  final bool initialHistory;

  const OrderHistoryScreen({super.key, this.initialHistory = false});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<Order> cartItems = [];
  List<ActivityHistory> histories = [];
  Map<String, PurchaseTransaction> _txById = {};
  String _historyFilter = 'all';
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
        ApiService.getAllPurchaseTransactions(),
      ]);
      if (!mounted) return;
      final transactions = results[2] as List<PurchaseTransaction>;
      setState(() {
        cartItems = results[0] as List<Order>;
        histories = results[1] as List<ActivityHistory>;
        _txById = {for (final tx in transactions) tx.id: tx};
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

  Future<void> _checkoutCart() async {
    if (cartItems.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CheckoutScreen(cartItems: cartItems, clearCartOnSuccess: true),
      ),
    );
    if (mounted) {
      await _loadData();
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
        appBar: AppBar(
          title: Text(
            widget.initialHistory ? 'Riwayat Aktivitas' : 'Keranjang',
          ),
        ),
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
                Text(
                  widget.initialHistory
                      ? 'Masuk untuk Melihat Riwayat'
                      : 'Masuk untuk Melihat Keranjang',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.initialHistory
                      ? 'Silakan masuk akun untuk melihat pembelian, login, dan riwayat refund.'
                      : 'Silakan masuk akun untuk mengelola keranjang belanja.',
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

    final title = widget.initialHistory ? 'Riwayat Aktivitas' : 'Keranjang';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (!widget.initialHistory && !isLoading && cartItems.isNotEmpty)
            IconButton(
              tooltip: 'Kosongkan Keranjang',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: _clearCart,
            ),
        ],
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
          : widget.initialHistory
          ? _buildHistoriesTab()
          : _buildCartTab(),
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
              itemBuilder: (context, index) =>
                  _buildOrderCard(cartItems[index]),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: const BoxDecoration(
            color: kCardColor,
            border: Border(top: BorderSide(color: Color(0xFF232836))),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Total Belanja',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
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
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _checkoutCart,
                    icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                    label: const Text(
                      'Checkout QRIS',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<ActivityHistory> get _filteredHistories {
    switch (_historyFilter) {
      case 'purchase':
        return histories.where((item) => item.isPurchase).toList();
      case 'login':
        return histories.where((item) => item.isLogin).toList();
      case 'refund':
        return histories.where((item) {
          final tx = item.transactionId == null
              ? null
              : _txById[item.transactionId!];
          return tx != null && tx.refundStatus.isNotEmpty;
        }).toList();
      default:
        return histories;
    }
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

    final filtered = _filteredHistories;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildFilterChip('Semua', 'all'),
                const SizedBox(width: 8),
                _buildFilterChip('Pembelian', 'purchase'),
                const SizedBox(width: 8),
                _buildFilterChip('Login', 'login'),
                const SizedBox(width: 8),
                _buildFilterChip('Refund', 'refund'),
              ],
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? RefreshIndicator(
                  color: kAccentColor,
                  onRefresh: _loadData,
                  child: ListView(
                    children: const [
                      SizedBox(height: 130),
                      Center(
                        child: Text(
                          'Tidak ada aktivitas untuk filter ini',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  color: kAccentColor,
                  onRefresh: _loadData,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _buildHistoryCard(filtered[index]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final active = _historyFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: kAccentColor,
      labelStyle: TextStyle(
        color: active ? kBgColor : Colors.white70,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _historyFilter = value),
    );
  }

  Widget _buildHistoryCard(ActivityHistory item) {
    final isPurchase = item.isPurchase;
    final isLogin = item.isLogin;
    final tx = item.transactionId == null ? null : _txById[item.transactionId!];
    final hasRefund = tx != null && tx.refundStatus.isNotEmpty;

    final badgeLabel = hasRefund
        ? 'REFUND â€¢ ${tx.refundStatus.toUpperCase()}'
        : (isPurchase
              ? 'PEMBELIAN â€¢ QRIS'
              : (isLogin ? 'LOGIN' : item.activity.toUpperCase()));
    final iconData = hasRefund
        ? Icons.assignment_return_outlined
        : (isPurchase
              ? Icons.qr_code_2_rounded
              : (isLogin ? Icons.login_rounded : Icons.history));
    final accent = hasRefund
        ? const Color(0xFF38BDF8)
        : (isLogin ? const Color(0xFF38BDF8) : kAccentColor);

    return Material(
      color: kCardColor,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isPurchase
            ? () => PurchaseDetailScreen.openFromActivity(context, item)
            : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: isPurchase
                ? Border.all(color: kAccentColor.withValues(alpha: 0.3))
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(iconData, color: accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeLabel,
                            style: TextStyle(
                              color: accent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (item.username.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '@${item.username}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.description,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (item.createdAt.isNotEmpty)
                          Text(
                            _formatDate(item.createdAt),
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        if (isPurchase)
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Detail Pembelian',
                                style: TextStyle(
                                  color: kAccentColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: kAccentColor,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
