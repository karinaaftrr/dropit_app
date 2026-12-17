import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../models/order.dart';
import '../../../models/product.dart';
import '../../../models/purchase_transaction.dart';
import '../../../models/user.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';
import '../../../widgets/qris_payment_card.dart';
import '../../auth/login_screen.dart';
import 'purchase_detail_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final Product? product;
  final int quantity;
  final List<Order>? cartItems;
  final bool clearCartOnSuccess;

  const CheckoutScreen({
    super.key,
    this.product,
    this.quantity = 1,
    this.cartItems,
    this.clearCartOnSuccess = false,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final noteController = TextEditingController();
  late final String _qrisReference;
  late final List<PurchaseItem> _items;

  User? _currentUser;
  bool _isLoggedIn = false;
  bool _isLoadingUser = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _qrisReference = ApiService.generateQrisReference(DateTime.now().toUtc());
    _items = _buildItems();
    _loadBuyerState();
  }

  @override
  void dispose() {
    noteController.dispose();
    super.dispose();
  }

  List<PurchaseItem> _buildItems() {
    if (widget.cartItems != null && widget.cartItems!.isNotEmpty) {
      return widget.cartItems!.map(PurchaseItem.fromOrder).toList();
    }
    if (widget.product != null) {
      return [PurchaseItem.fromProduct(widget.product!, widget.quantity)];
    }
    return const [];
  }

  Future<void> _loadBuyerState() async {
    setState(() => _isLoadingUser = true);
    final loggedIn = await ApiService.isLoggedIn();
    User? user;
    if (loggedIn) {
      user = await ApiService.getCachedUser();
      if (user == null) {
        try {
          user = await ApiService.getProfile();
        } catch (_) {}
      }
    }

    if (!mounted) return;
    setState(() {
      _isLoggedIn = loggedIn;
      _currentUser = user;
      _isLoadingUser = false;
    });
  }

  int get _totalQuantity =>
      _items.fold<int>(0, (sum, item) => sum + item.quantity);

  int get _totalAmount =>
      _items.fold<int>(0, (sum, item) => sum + item.subtotal);

  Future<void> _goToLogin() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (mounted) {
      await _loadBuyerState();
    }
  }

  Future<void> _confirmQrisPayment() async {
    if (_items.isEmpty || _isSubmitting) return;

    if (!_isLoggedIn) {
      await _goToLogin();
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final tx = await ApiService.completeQrisPurchase(
        items: _items,
        referenceCode: _qrisReference,
        note: noteController.text,
        clearCartAfter: widget.clearCartOnSuccess,
        buyerOverride: _currentUser,
      );

      if (!mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PurchaseDetailScreen(transaction: tx),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: kDangerColor,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalText = Order.formatRupiah(_totalAmount);

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout QRIS')),
      body: _items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shopping_bag_outlined,
                      size: 56,
                      color: kAccentColor,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Tidak Ada Produk untuk Checkout',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Pilih produk terlebih dahulu sebelum melanjutkan pembayaran QRIS.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                if (_isLoadingUser)
                  const LinearProgressIndicator(color: kAccentColor),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildBuyerCard(),
                      const SizedBox(height: 14),
                      _buildItemsCard(totalText),
                      const SizedBox(height: 14),
                      _buildPaymentMethodBanner(),
                      const SizedBox(height: 14),
                      QrisPaymentCard(
                        referenceCode: _qrisReference,
                        amountText: totalText,
                        statusText: 'Menunggu Pembayaran',
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: kCardColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Catatan Pembelian (Opsional)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: noteController,
                              enabled: !_isSubmitting,
                              maxLines: 2,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: kBgColor,
                                hintText:
                                    'Contoh: Tolong kemas dengan bubble wrap',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _buildBottomBar(totalText),
              ],
            ),
    );
  }

  Widget _buildBuyerCard() {
    if (!_isLoggedIn) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kCardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kDangerColor.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            const Icon(Icons.lock_outline, color: kDangerColor),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Belum Masuk Akun',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Masuk agar pembelian tercatat atas username Anda.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _goToLogin,
              child: const Text(
                'Masuk',
                style: TextStyle(
                  color: kAccentColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final user = _currentUser;
    final usernameText = (user?.username.isNotEmpty == true)
        ? '@${user!.username}'
        : (user?.email ?? 'Pengguna');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: kAccentColor.withValues(alpha: 0.16),
            child: const Icon(Icons.person_outline, color: kAccentColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pembeli',
                  style: TextStyle(color: Colors.grey, fontSize: 11),
                ),
                Text(
                  usernameText,
                  style: const TextStyle(
                    color: kAccentColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                if (user != null && user.fullName.isNotEmpty)
                  Text(
                    '${user.fullName} â€¢ ${user.email}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsCard(String totalText) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan Produk ($_totalQuantity produk)',
            style: const TextStyle(
              color: kAccentColor,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(_items.length, (index) {
            final item = _items[index];
            return Column(
              children: [
                if (index > 0) const Divider(height: 18),
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: kBgColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: item.thumbnail.isNotEmpty
                          ? MolaNetworkImage(
                              url: item.thumbnail,
                              fit: BoxFit.contain,
                            )
                          : const Icon(Icons.inventory_2_outlined),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.productTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${item.unitPriceText} Ã— ${item.quantity}',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.subtotalText,
                      style: const TextStyle(
                        color: kAccentColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            );
          }),
          const Divider(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Beli Produk',
                style: TextStyle(color: Colors.grey),
              ),
              Text(
                '$_totalQuantity produk â€¢ $totalText',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAccentColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const QrisBadge(),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pembayaran QRIS',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 2),
                Text(
                  'Tekan Bayar QRIS untuk menyelesaikan transaksi demo. Riwayat pembayaran langsung tercatat. Tidak ada transfer uang.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.check_circle, color: kAccentColor, size: 20),
        ],
      ),
    );
  }

  Widget _buildBottomBar(String totalText) {
    return Container(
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
                    'Total Pembayaran QRIS',
                    style: TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                  Text(
                    totalText,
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
                onPressed: _isSubmitting ? null : _confirmQrisPayment,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: kBgColor,
                        ),
                      )
                    : const Icon(Icons.qr_code_scanner_rounded, size: 18),
                label: Text(
                  _isLoggedIn ? 'Bayar QRIS' : 'Masuk & Bayar',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
