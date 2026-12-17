import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../models/product.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';
import '../../auth/login_screen.dart';
import '../orders/checkout_screen.dart';
import '../orders/order_history_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final bool isAdmin;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.isAdmin = false,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Product product;
  int quantity = 1;
  bool isLoading = false;
  bool isAddingToCart = false;

  @override
  void initState() {
    super.initState();
    product = widget.product;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() => isLoading = true);
    try {
      final detail = await ApiService.getProductDetail(product.id);
      if (!mounted) return;
      setState(() => product = detail);
    } catch (_) {
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _addToCart() async {
    final loggedIn = await ApiService.isLoggedIn();
    if (!loggedIn) {
      if (!mounted) return;
      final goLogin = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Masuk Terlebih Dahulu'),
          content: const Text(
            'Silakan masuk akun terlebih dahulu untuk menambahkan produk ke keranjang.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Nanti'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Masuk', style: TextStyle(color: kAccentColor)),
            ),
          ],
        ),
      );
      if (goLogin == true && mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
      return;
    }

    setState(() => isAddingToCart = true);

    try {
      await ApiService.buyProduct(product, quantity);
      if (!mounted) return;
      await _showCartAddedDialog();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: kDangerColor,
        ),
      );
    } finally {
      if (mounted) setState(() => isAddingToCart = false);
    }
  }

  Future<void> _showCartAddedDialog() {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: kCardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close, color: Colors.grey),
                ),
              ),
              const Icon(
                Icons.check_circle_outline,
                color: kAccentColor,
                size: 52,
              ),
              const SizedBox(height: 12),
              const Text(
                'Berhasil Ditambahkan',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                '${product.title} (x$quantity) berhasil ditambahkan ke keranjang.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 44),
                        side: const BorderSide(color: Colors.grey),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Tutup'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const OrderHistoryScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 44),
                      ),
                      child: const Text(
                        'Keranjang',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _goToCheckout() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(product: product, quantity: quantity),
      ),
    );
  }

  void _increaseQuantity() {
    if (product.stock <= 0) {
      _showStockLimitMessage('Stok produk ini sedang habis.');
      return;
    }
    if (quantity >= product.stock) {
      _showStockLimitMessage(
        'Jumlah maksimal untuk produk ini adalah ${product.stock}.',
      );
      return;
    }
    setState(() => quantity++);
  }

  void _showStockLimitMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: kDangerColor),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Produk')),
      body: Column(
        children: [
          if (isLoading) const LinearProgressIndicator(color: kAccentColor),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  height: 240,
                  decoration: BoxDecoration(
                    color: kCardColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: product.thumbnail.isNotEmpty
                      ? MolaNetworkImage(
                          url: product.thumbnail,
                          fit: BoxFit.contain,
                          fallback: const Icon(
                            Icons.image_not_supported,
                            size: 48,
                          ),
                        )
                      : const Icon(Icons.inventory_2_outlined, size: 48),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${product.category.toUpperCase()} â€¢ ${product.sku}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                    if (product.weight != null)
                      Text(
                        '${product.weight} kg',
                        style: const TextStyle(color: Colors.grey),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  product.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      product.hargaText,
                      style: const TextStyle(
                        color: kAccentColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Stok: ${product.stock}',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Deskripsi',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  product.description.isEmpty
                      ? 'Tidak ada deskripsi.'
                      : product.description,
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            color: kCardColor,
            child: Row(
              children: widget.isAdmin
                  ? [
                      Expanded(
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: kBgColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: kAccentColor.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Text(
                            'Mode Admin - Pembelian Dinonaktifkan',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: kAccentColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ]
                  : [
                      IconButton(
                        onPressed: quantity > 1
                            ? () => setState(() => quantity--)
                            : null,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text(
                        '$quantity',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        onPressed: _increaseQuantity,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_circle_outline),
                        color: product.stock > 0 && quantity < product.stock
                            ? kAccentColor
                            : Colors.grey,
                        tooltip: quantity >= product.stock
                            ? 'Stok maksimal'
                            : 'Tambah jumlah',
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 52,
                        height: 48,
                        child: Tooltip(
                          message: 'Tambah ke Keranjang',
                          child: OutlinedButton(
                            onPressed: isAddingToCart ? null : _addToCart,
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              foregroundColor: kAccentColor,
                              side: const BorderSide(color: kAccentColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: isAddingToCart
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: kAccentColor,
                                    ),
                                  )
                                : const Icon(Icons.add_shopping_cart_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _goToCheckout,
                          child: const Text(
                            'Beli Sekarang',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }
}
