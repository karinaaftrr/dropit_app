import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../main.dart';
import '../../../models/category.dart';
import '../../../models/product.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';

class AdminProductFormScreen extends StatefulWidget {
  final Product? product;

  const AdminProductFormScreen({super.key, this.product});

  @override
  State<AdminProductFormScreen> createState() => _AdminProductFormScreenState();
}

class _AdminProductFormScreenState extends State<AdminProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController nameController;
  late final TextEditingController skuController;
  late final TextEditingController slugController;
  late final TextEditingController priceController;
  late final TextEditingController stockController;
  late final TextEditingController weightController;
  late final TextEditingController descriptionController;

  late bool isActive;
  int? selectedCategoryId;
  List<Category> categories = [];
  bool isLoadingCategories = true;

  Uint8List? _pickedImageBytes;
  String? _pickedImageName;
  bool isSaving = false;

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    nameController = TextEditingController(text: p?.title ?? '');
    skuController = TextEditingController(
      text: (p == null || p.sku == '-') ? '' : p.sku,
    );
    slugController = TextEditingController(text: p?.slug ?? '');
    priceController = TextEditingController(
      text: p == null ? '' : p.hargaRupiah.toString(),
    );
    stockController = TextEditingController(
      text: p == null ? '' : p.stock.toString(),
    );
    weightController = TextEditingController(
      text: p?.weight != null ? p!.weight.toString() : '',
    );
    descriptionController = TextEditingController(text: p?.description ?? '');
    isActive = p?.isActive ?? true;
    selectedCategoryId = p?.categoryId;
    _loadCategories();
  }

  @override
  void dispose() {
    nameController.dispose();
    skuController.dispose();
    slugController.dispose();
    priceController.dispose();
    stockController.dispose();
    weightController.dispose();
    descriptionController.dispose();
    super.dispose();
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
        isLoadingCategories = false;
      });
    } catch (_) {
      if (mounted) setState(() => isLoadingCategories = false);
    }
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1200,
      maxHeight: 1200,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedImageBytes = bytes;
      _pickedImageName = picked.name;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final parsedPrice = double.parse(priceController.text.trim());
    final parsedStock = int.parse(stockController.text.trim());
    final rawWeight = weightController.text.trim();
    final parsedWeight = rawWeight.isEmpty ? null : double.parse(rawWeight);

    setState(() => isSaving = true);
    try {
      if (_isEdit) {
        await ApiService.updateProduct(
          id: widget.product!.id,
          categoryId: selectedCategoryId,
          name: nameController.text,
          slug: slugController.text,
          sku: skuController.text,
          description: descriptionController.text,
          price: parsedPrice,
          stock: parsedStock,
          weight: parsedWeight,
          isActive: isActive,
          imageBytes: _pickedImageBytes,
          imageName: _pickedImageName,
          existingThumbnail: _pickedImageBytes == null
              ? widget.product?.thumbnail
              : null,
        );
      } else {
        await ApiService.createProduct(
          categoryId: selectedCategoryId,
          name: nameController.text,
          slug: slugController.text,
          sku: skuController.text,
          description: descriptionController.text,
          price: parsedPrice,
          stock: parsedStock,
          weight: parsedWeight,
          isActive: isActive,
          imageBytes: _pickedImageBytes,
          imageName: _pickedImageName,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? 'Produk berhasil diperbarui'
                : 'Produk berhasil ditambahkan',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: kDangerColor,
        ),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingUrl = widget.product?.thumbnail ?? '';

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Produk' : 'Tambah Produk')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GestureDetector(
              onTap: isSaving ? null : _pickImage,
              child: Container(
                height: 170,
                decoration: BoxDecoration(
                  color: kCardColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: _pickedImageBytes != null
                    ? Image.memory(_pickedImageBytes!, fit: BoxFit.contain)
                    : (existingUrl.isNotEmpty
                          ? MolaNetworkImage(
                              url: existingUrl,
                              fit: BoxFit.contain,
                              fallback: _imagePlaceholder(),
                            )
                          : _imagePlaceholder()),
              ),
            ),
            if (_pickedImageBytes != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: isSaving
                      ? null
                      : () => setState(() {
                          _pickedImageBytes = null;
                          _pickedImageName = null;
                        }),
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Hapus gambar terpilih'),
                ),
              ),
            const SizedBox(height: 16),
            _label('Kategori'),
            isLoadingCategories
                ? const LinearProgressIndicator(color: kAccentColor)
                : DropdownButtonFormField<int?>(
                    initialValue: selectedCategoryId,
                    dropdownColor: kCardColor,
                    decoration: const InputDecoration(
                      hintText: 'Pilih kategori (opsional)',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Tanpa Kategori'),
                      ),
                      ...categories.map((c) {
                        return DropdownMenuItem<int?>(
                          value: c.id,
                          child: Text(
                            '${c.name}${c.isActive ? '' : ' (Nonaktif)'}',
                          ),
                        );
                      }),
                    ],
                    onChanged: isSaving
                        ? null
                        : (val) => setState(() => selectedCategoryId = val),
                  ),
            const SizedBox(height: 16),
            _label('Nama Produk *'),
            TextFormField(
              controller: nameController,
              decoration: const InputDecoration(
                hintText: 'Contoh: Samsung Galaxy A55',
              ),
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'Nama produk wajib diisi'
                  : null,
            ),
            const SizedBox(height: 16),
            _label('SKU *'),
            TextFormField(
              controller: skuController,
              decoration: const InputDecoration(
                hintText: 'Contoh: HP-SAM-A55-001',
              ),
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'SKU wajib diisi dan unik'
                  : null,
            ),
            const SizedBox(height: 16),
            _label('Slug (opsional)'),
            TextFormField(
              controller: slugController,
              decoration: const InputDecoration(
                hintText: 'Kosongkan untuk otomatis dari nama',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Harga (Rp) *'),
                      TextFormField(
                        controller: priceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(hintText: '5499000'),
                        validator: (val) {
                          final n = double.tryParse((val ?? '').trim());
                          if (n == null || n < 0) return 'Harga tidak valid';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Stok *'),
                      TextFormField(
                        controller: stockController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: '25'),
                        validator: (val) {
                          final n = int.tryParse((val ?? '').trim());
                          if (n == null || n < 0) return 'Stok tidak valid';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _label('Berat (kg, opsional)'),
            TextFormField(
              controller: weightController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(hintText: 'Contoh: 0.25'),
              validator: (val) {
                final text = (val ?? '').trim();
                if (text.isEmpty) return null;
                final n = double.tryParse(text);
                if (n == null || n < 0) return 'Berat tidak valid';
                return null;
              },
            ),
            const SizedBox(height: 16),
            _label('Deskripsi (opsional)'),
            TextFormField(
              controller: descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Masukkan deskripsi produk',
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Produk Aktif'),
              activeThumbColor: kAccentColor,
              value: isActive,
              onChanged: isSaving
                  ? null
                  : (val) => setState(() => isActive = val),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: isSaving ? null : _save,
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kBgColor,
                      ),
                    )
                  : Text(
                      _isEdit ? 'Simpan Perubahan' : 'Tambah Produk',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 36,
            color: Colors.grey,
          ),
          SizedBox(height: 8),
          Text(
            'Pilih gambar produk (opsional)',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w500)),
    );
  }
}
