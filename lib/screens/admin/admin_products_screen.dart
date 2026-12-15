import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/product.dart';
import '../../services/api_service.dart';
import '../../widgets/mola_network_image.dart';
import 'admin_product_form_screen.dart';

class AdminProductsScreen extends StatefulWidget {
  final bool embedded;
  final ValueListenable<int>? refreshTrigger;
  final VoidCallback? onDataChanged;

  const AdminProductsScreen({
    super.key,
    this.embedded = false,
    this.refreshTrigger,
    this.onDataChanged,
  });

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  final searchController = TextEditingController();
  List<Product> products = [];
  String _statusFilter = 'all';
  bool isLoading = true;
  String? errorMessage;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger?.addListener(_onExternalRefresh);
    _loadProducts();
  }

  @override
  void didUpdateWidget(covariant AdminProductsScreen oldWidget) {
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
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final result = await ApiService.getProducts(
        search: searchController.text.trim(),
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

  List<Product> get _filteredProducts {
    final query = searchController.text.trim().toLowerCase();
    return products.where((p) {
      if (_statusFilter == 'active' && !p.isActive) return false;
      if (_statusFilter == 'inactive' && p.isActive) return false;
      if (_statusFilter == 'low_stock' && (p.stock <= 0 || p.stock > 5)) {
        return false;
      }
      if (_statusFilter == 'out_of_stock' && p.stock > 0) return false;
      if (query.isEmpty) return true;
      return '${p.title} ${p.sku} ${p.category}'.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _openForm([Product? product]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminProductFormScreen(product: product),
      ),
    );
    if (changed == true) {
      _hasChanges = true;
      widget.onDataChanged?.call();
      await _loadProducts();
    }
  }

  Future<void> _deleteProduct(Product product) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Produk'),
        content: Text('Yakin ingin menghapus "${product.title}"?'),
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
      await ApiService.deleteProduct(product.id);
      if (!mounted) return;
      _hasChanges = true;
      widget.onDataChanged?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Produk berhasil dihapus')),
      );
      await _loadProducts();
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

  @override
  Widget build(BuildContext context) {
    final content = _buildContent();

    if (widget.embedded) {
      return Stack(
        children: [
          content,
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              heroTag: 'fab_admin_products_embedded',
              backgroundColor: kAccentColor,
              foregroundColor: kBgColor,
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text(
                'Produk',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _hasChanges);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Kelola Produk')),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'fab_admin_products',
          backgroundColor: kAccentColor,
          foregroundColor: kBgColor,
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add),
          label: const Text(
            'Produk',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: content,
      ),
    );
  }

  Widget _buildContent() {
    final activeCount = products.where((p) => p.isActive).length;
    final lowStockCount = products
        .where((p) => p.stock > 0 && p.stock <= 5)
        .length;
    final outStockCount = products.where((p) => p.stock <= 0).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _statChip('Total', '${products.length}', kAccentColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statChip('Aktif', '$activeCount', Colors.white),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statChip(
                  'Stok ≤5',
                  '$lowStockCount',
                  const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statChip('Habis', '$outStockCount', kDangerColor),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: TextField(
            controller: searchController,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _loadProducts(),
            decoration: InputDecoration(
              hintText: 'Cari nama, SKU, atau kategori...',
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
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _filterChip('Semua', 'all'),
              const SizedBox(width: 8),
              _filterChip('Aktif', 'active'),
              const SizedBox(width: 8),
              _filterChip('Stok Menipis', 'low_stock'),
              const SizedBox(width: 8),
              _filterChip('Habis', 'out_of_stock'),
              const SizedBox(width: 8),
              _filterChip('Nonaktif', 'inactive'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _statChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.grey, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _statusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: kAccentColor,
      labelStyle: TextStyle(
        color: active ? kBgColor : Colors.white70,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _statusFilter = value),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: kAccentColor),
      );
    }

    if (errorMessage != null) {
      return Center(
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
                onPressed: _loadProducts,
                child: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    final filtered = _filteredProducts;

    if (filtered.isEmpty) {
      return RefreshIndicator(
        color: kAccentColor,
        onRefresh: _loadProducts,
        child: ListView(
          children: [
            const SizedBox(height: 90),
            const Icon(
              Icons.inventory_2_outlined,
              size: 52,
              color: Colors.grey,
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'Produk tidak ditemukan',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 6),
            const Center(
              child: Text(
                'Coba ubah kata kunci atau filter produk.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: OutlinedButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add),
                label: const Text('Tambah Produk'),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: kAccentColor,
      onRefresh: _loadProducts,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final product = filtered[index];
          final stockColor = product.stock <= 0
              ? kDangerColor
              : (product.stock <= 5 ? const Color(0xFFF59E0B) : Colors.white70);

          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: product.isActive
                    ? const Color(0xFF232836)
                    : kDangerColor.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: kBgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: product.thumbnail.isNotEmpty
                      ? MolaNetworkImage(
                          url: product.thumbnail,
                          fit: BoxFit.cover,
                        )
                      : const Icon(Icons.inventory_2_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              product.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _statusBadge(product.isActive),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${product.category} • SKU: ${product.sku}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            product.hargaText,
                            style: const TextStyle(
                              color: kAccentColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: stockColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              product.stock <= 0
                                  ? 'Stok Habis'
                                  : 'Stok: ${product.stock}',
                              style: TextStyle(
                                color: stockColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Edit',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: () => _openForm(product),
                    ),
                    IconButton(
                      tooltip: 'Hapus',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: kDangerColor,
                        size: 20,
                      ),
                      onPressed: () => _deleteProduct(product),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _statusBadge(bool isActive) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isActive
            ? kAccentColor.withValues(alpha: 0.16)
            : Colors.grey.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isActive ? 'Aktif' : 'Nonaktif',
        style: TextStyle(
          color: isActive ? kAccentColor : Colors.grey,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
