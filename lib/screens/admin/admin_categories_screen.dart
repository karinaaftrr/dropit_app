import 'package:flutter/material.dart';

import '../../main.dart';
import '../../models/category.dart';
import '../../services/api_service.dart';
import '../../widgets/mola_network_image.dart';
import 'admin_category_form_screen.dart';

class AdminCategoriesScreen extends StatefulWidget {
  const AdminCategoriesScreen({super.key});

  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  List<Category> categories = [];
  bool isLoading = true;
  String? errorMessage;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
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

  Future<void> _openForm([Category? category]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminCategoryFormScreen(category: category),
      ),
    );
    if (changed == true) {
      _hasChanges = true;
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
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _hasChanges);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Kelola Kategori')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: kAccentColor,
          foregroundColor: kBgColor,
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add),
          label: const Text(
            'Kategori',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: _buildBody(),
      ),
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
              Text(errorMessage!, style: const TextStyle(color: Colors.grey)),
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

    if (categories.isEmpty) {
      return const Center(
        child: Text(
          'Belum ada kategori',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return RefreshIndicator(
      color: kAccentColor,
      onRefresh: _loadCategories,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final category = categories[index];
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kCardColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: kBgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: category.imageUrl.isNotEmpty
                      ? MolaNetworkImage(
                          url: category.imageUrl,
                          fit: BoxFit.cover,
                          fallback: const Icon(Icons.category_outlined),
                        )
                      : const Icon(Icons.category_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (category.slug.isNotEmpty)
                        Text(
                          category.slug,
                          style: const TextStyle(
                            color: kAccentColor,
                            fontSize: 12,
                          ),
                        ),
                      if (category.description.isNotEmpty)
                        Text(
                          category.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _openForm(category),
                ),
                IconButton(
                  tooltip: 'Hapus',
                  icon: const Icon(Icons.delete_outline, color: kDangerColor),
                  onPressed: () => _deleteCategory(category),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
