import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/category.dart';
import '../../models/product.dart';
import '../../services/api_service.dart';
import '../../widgets/mola_network_image.dart';
import '../orders/order_history_screen.dart';
import 'product_detail_screen.dart';
import '../profile/profile_screen.dart';

class ProductListScreen extends StatefulWidget {
  final bool embedded;
  final ValueListenable<int>? refreshTrigger;

  const ProductListScreen({
    super.key,
    this.embedded = false,
    this.refreshTrigger,
  });

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final searchController = TextEditingController();

  List<Product> products = [];
  List<Category> categories = [];
  bool isLoading = true;
  String? errorMessage;
  int? selectedCategoryId;

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger?.addListener(_onExternalRefresh);
    _loadInitial();
  }

  @override
  void didUpdateWidget(covariant ProductListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      oldWidget.refreshTrigger?.removeListener(_onExternalRefresh);
      widget.refreshTrigger?.addListener(_onExternalRefresh);
    }
  }

  @override
  void dispose() {
    widget.refreshTrigger?.removeListener(_onExternalRefresh);
    searchController.dispose();
    super.dispose();
  }

  void _onExternalRefresh() {
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    await Future.wait([_loadCategories(), _loadProducts()]);
  }

  Future<void> _loadCategories() async {
    try {
      final result = await ApiService.getCategories();
      if (!mounted) return;
      setState(() {
        categories = result;
        if (selectedCategoryId != null &&
            !categories.any((c) => c.id == selectedCategoryId)) {
          selectedCategoryId = null;
        }
      });
    } catch (_) {
      // Katalog tetap dapat dimuat meskipun daftar kategori gagal diambil.
    }
  }

  Future<void> _loadProducts() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final result = await ApiService.getProducts(
        search: searchController.text.trim(),
        categoryId: selectedCategoryId,
      );
      if (!mounted) return;
      setState(() {
        products = result;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = e.toString().replaceFirst('Exception: ', '');
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayed = products;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: searchController,
            onSubmitted: (_) => _loadProducts(),
            decoration: InputDecoration(
              hintText: 'Cari nama atau SKU produk...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  searchController.clear();
                  _loadProducts();
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('Semua'),
                  selected: selectedCategoryId == null,
                  selectedColor: kAccentColor,
                  labelStyle: TextStyle(
                    color: selectedCategoryId == null
                        ? kBgColor
                        : Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) {
                    if (selectedCategoryId != null) {
                      setState(() => selectedCategoryId = null);
                      _loadProducts();
                    }
                  },
                ),
              ),
              ...categories.map((category) {
                final active = selectedCategoryId == category.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(category.name),
                    selected: active,
                    selectedColor: kAccentColor,
                    labelStyle: TextStyle(
                      color: active ? kBgColor : Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) {
                      setState(() {
                        selectedCategoryId = active ? null : category.id;
                      });
                      _loadProducts();
                    },
                  ),
                );
              }),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Katalog Produk (${displayed.length})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(child: _buildList(displayed)),
      ],
    );

    if (widget.embedded) return content;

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
            icon: const Icon(Icons.shopping_bag_outlined),
            tooltip: 'Riwayat Pembelian',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profil',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildList(List<Product> list) {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: kAccentColor),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(errorMessage!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _loadProducts,
              child: const Text('Muat Ulang'),
            ),
          ],
        ),
      );
    }

    if (list.isEmpty) {
      return const Center(
        child: Text(
          'Produk tidak ditemukan',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return RefreshIndicator(
      color: kAccentColor,
      onRefresh: _loadInitial,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        itemCount: list.length,
        itemBuilder: (context, index) {
          final product = list[index];
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductDetailScreen(product: product),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: kCardColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Center(
                      child: product.thumbnail.isNotEmpty
                          ? MolaNetworkImage(
                              url: product.thumbnail,
                              fit: BoxFit.contain,
                            )
                          : const Icon(Icons.inventory_2_outlined, size: 36),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.hargaText,
                    style: const TextStyle(
                      color: kAccentColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Stok: ${product.stock}',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
