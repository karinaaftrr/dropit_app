import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../models/category.dart';
import '../../../models/product.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';
import '../orders/order_history_screen.dart';
import 'product_detail_screen.dart';
import '../profile/profile_screen.dart';

class ProductListScreen extends StatefulWidget {
  final bool embedded;
  final ValueListenable<int>? refreshTrigger;
  final bool isAdmin;

  const ProductListScreen({
    super.key,
    this.embedded = false,
    this.refreshTrigger,
    this.isAdmin = false,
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
  bool _filterExpanded = false;
  int _requestId = 0;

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
            !categories.any((c) => c.id == selectedCategoryId && c.isActive)) {
          selectedCategoryId = null;
        }
      });
    } catch (_) {
      // Katalog tetap dapat dimuat meskipun daftar kategori gagal diambil.
    }
  }

  Future<void> _loadProducts() async {
    if (!mounted) return;
    final requestId = ++_requestId;
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final result = await ApiService.getProducts(
        search: searchController.text.trim(),
        categoryId: selectedCategoryId,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        products = result;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        errorMessage = e.toString().replaceFirst('Exception: ', '');
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayed = products.where((product) => product.isActive).toList();

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchController,
                  onSubmitted: (_) => _loadProducts(),
                  decoration: InputDecoration(
                    hintText: 'Cari produk...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'Hapus pencarian',
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: () {
                        searchController.clear();
                        _loadProducts();
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: _filterExpanded || selectedCategoryId != null
                    ? kAccentColor.withValues(alpha: 0.15)
                    : kCardColor,
                borderRadius: BorderRadius.circular(12),
                child: IconButton(
                  tooltip: _filterExpanded ? 'Tutup filter' : 'Filter kategori',
                  constraints: const BoxConstraints(
                    minWidth: 52,
                    minHeight: 52,
                  ),
                  icon: Icon(
                    _filterExpanded ? Icons.close_rounded : Icons.tune_rounded,
                    color: _filterExpanded || selectedCategoryId != null
                        ? kAccentColor
                        : Colors.white70,
                  ),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    setState(() => _filterExpanded = !_filterExpanded);
                  },
                ),
              ),
            ],
          ),
        ),
        if (selectedCategoryId != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Kategori: ${categories.where((c) => c.id == selectedCategoryId).map((c) => c.name).join()}',
                    style: const TextStyle(color: kAccentColor, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: () => _selectCategory(null),
                  child: const Text('Reset'),
                ),
              ],
            ),
          ),
        if (_filterExpanded && MediaQuery.viewInsetsOf(context).bottom == 0)
          _buildCategoryPanel(),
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
            tooltip: 'Keranjang',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.history_outlined),
            tooltip: 'Riwayat Pembelian',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      const OrderHistoryScreen(initialHistory: true),
                ),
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

  void _selectCategory(int? categoryId) {
    setState(() {
      selectedCategoryId = categoryId;
      _filterExpanded = false;
    });
    _loadProducts();
  }

  Widget _buildCategoryPanel() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kCardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAccentColor.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kategori produk',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.20,
              ),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _categoryChip('Semua', null),
                    ...categories
                        .where((category) => category.isActive)
                        .map((c) => _categoryChip(c.name, c.id)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryChip(String name, int? id) {
    final active = selectedCategoryId == id;
    return ChoiceChip(
      label: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      selected: active,
      selectedColor: kAccentColor,
      checkmarkColor: kBgColor,
      labelStyle: TextStyle(
        color: active ? kBgColor : Colors.white70,
        fontSize: 12,
      ),
      onSelected: (_) => _selectCategory(id),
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
                  builder: (_) => ProductDetailScreen(
                    product: product,
                    isAdmin: widget.isAdmin,
                  ),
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
