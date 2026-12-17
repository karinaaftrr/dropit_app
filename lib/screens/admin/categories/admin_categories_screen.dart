import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';

import '../../../main.dart';
import '../../../models/category.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';
import 'admin_category_form_screen.dart';

class AdminCategoriesScreen extends StatefulWidget {
  final bool embedded;
  final ValueListenable<int>? refreshTrigger;
  final VoidCallback? onDataChanged;

  const AdminCategoriesScreen({
    super.key,
    this.embedded = false,
    this.refreshTrigger,
    this.onDataChanged,
  });

  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  final searchController = TextEditingController();
  List<Category> categories = [];
  String _statusFilter = 'all';
  bool isLoading = true;
  String? errorMessage;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger?.addListener(_onExternalRefresh);
    _loadCategories();
  }

  @override
  void didUpdateWidget(covariant AdminCategoriesScreen oldWidget) {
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
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final result = await ApiService.getCategories();
      if (!mounted) return;
      setState(() {
        categories = result;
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

  List<Category> get _filteredCategories {
    final query = searchController.text.trim().toLowerCase();
    return categories.where((c) {
      if (_statusFilter == 'active' && !c.isActive) return false;
      if (_statusFilter == 'inactive' && c.isActive) return false;
      if (query.isEmpty) return true;
      return '${c.name} ${c.slug} ${c.description}'.toLowerCase().contains(
        query,
      );
    }).toList();
  }

  Future<void> _openForm([Category? category]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminCategoryFormScreen(category: category),
      ),
    );
    if (changed == true) {
      _hasChanges = true;
      widget.onDataChanged?.call();
      await _loadCategories();
    }
  }

  Future<void> _deleteCategory(Category category) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Kategori'),
        content: Text('Yakin ingin menghapus kategori "${category.name}"?'),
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
      await ApiService.deleteCategory(category.id);
      if (!mounted) return;
      _hasChanges = true;
      widget.onDataChanged?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kategori berhasil dihapus')),
      );
      await _loadCategories();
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
              heroTag: 'fab_admin_categories_embedded',
              backgroundColor: kAccentColor,
              foregroundColor: kBgColor,
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text(
                'Kategori',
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
        appBar: AppBar(title: const Text('Kelola Kategori')),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'fab_admin_categories',
          backgroundColor: kAccentColor,
          foregroundColor: kBgColor,
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add),
          label: const Text(
            'Kategori',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: content,
      ),
    );
  }

  Widget _buildContent() {
    final activeCount = categories.where((c) => c.isActive).length;
    final inactiveCount = categories.length - activeCount;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _statChip(
                  'Total Kategori',
                  '${categories.length}',
                  kAccentColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statChip('Aktif', '$activeCount', Colors.white),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statChip('Nonaktif', '$inactiveCount', Colors.grey),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: TextField(
            controller: searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari nama atau slug kategori...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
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
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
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
                onPressed: _loadCategories,
                child: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    final filtered = _filteredCategories;

    if (filtered.isEmpty) {
      return RefreshIndicator(
        color: kAccentColor,
        onRefresh: _loadCategories,
        child: ListView(
          children: [
            const SizedBox(height: 90),
            const Icon(Icons.category_outlined, size: 52, color: Colors.grey),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'Belum ada kategori',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: OutlinedButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add),
                label: const Text('Tambah Kategori'),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: kAccentColor,
      onRefresh: _loadCategories,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final category = filtered[index];
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: category.isActive
                    ? const Color(0xFF232836)
                    : kDangerColor.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: kBgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: category.imageUrl.isNotEmpty
                      ? MolaNetworkImage(
                          url: category.imageUrl,
                          fit: BoxFit.cover,
                          fallback: const Icon(
                            Icons.category_outlined,
                            color: kAccentColor,
                          ),
                        )
                      : const Icon(
                          Icons.category_outlined,
                          color: kAccentColor,
                        ),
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
                              category.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _statusBadge(category.isActive),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (category.slug.isNotEmpty)
                            Flexible(
                              child: Text(
                                '/${category.slug}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: kAccentColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          if (category.productsCount != null) ...[
                            if (category.slug.isNotEmpty)
                              const Text(
                                ' â€¢ ',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            Text(
                              '${category.productsCount} produk',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (category.description.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          category.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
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
                      onPressed: () => _openForm(category),
                    ),
                    IconButton(
                      tooltip: 'Hapus',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: kDangerColor,
                        size: 20,
                      ),
                      onPressed: () => _deleteCategory(category),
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
