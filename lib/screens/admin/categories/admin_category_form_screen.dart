import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../main.dart';
import '../../../models/category.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';

class AdminCategoryFormScreen extends StatefulWidget {
  final Category? category;

  const AdminCategoryFormScreen({super.key, this.category});

  @override
  State<AdminCategoryFormScreen> createState() =>
      _AdminCategoryFormScreenState();
}

class _AdminCategoryFormScreenState extends State<AdminCategoryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController nameController;
  late final TextEditingController slugController;
  late final TextEditingController descriptionController;
  late bool isActive;

  Uint8List? _pickedImageBytes;
  String? _pickedImageName;
  bool isSaving = false;

  bool get _isEdit => widget.category != null;

  @override
  void initState() {
    super.initState();
    final c = widget.category;
    nameController = TextEditingController(text: c?.name ?? '');
    slugController = TextEditingController(text: c?.slug ?? '');
    descriptionController = TextEditingController(text: c?.description ?? '');
    isActive = c?.isActive ?? true;
  }

  @override
  void dispose() {
    nameController.dispose();
    slugController.dispose();
    descriptionController.dispose();
    super.dispose();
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

    setState(() => isSaving = true);
    try {
      if (_isEdit) {
        await ApiService.updateCategory(
          id: widget.category!.id,
          name: nameController.text,
          slug: slugController.text,
          description: descriptionController.text,
          isActive: isActive,
          imageBytes: _pickedImageBytes,
          imageName: _pickedImageName,
        );
      } else {
        await ApiService.createCategory(
          name: nameController.text,
          slug: slugController.text,
          description: descriptionController.text,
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
                ? 'Kategori berhasil diperbarui'
                : 'Kategori berhasil ditambahkan',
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
    final existingUrl = widget.category?.imageUrl ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Kategori' : 'Tambah Kategori'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GestureDetector(
              onTap: isSaving ? null : _pickImage,
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  color: kCardColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: _pickedImageBytes != null
                    ? Image.memory(_pickedImageBytes!, fit: BoxFit.cover)
                    : (existingUrl.isNotEmpty
                          ? MolaNetworkImage(
                              url: existingUrl,
                              fit: BoxFit.cover,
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
            _label('Nama Kategori *'),
            TextFormField(
              controller: nameController,
              decoration: const InputDecoration(
                hintText: 'Contoh: Peralatan Rumah',
              ),
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'Nama kategori wajib diisi'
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
            _label('Deskripsi (opsional)'),
            TextFormField(
              controller: descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Deskripsi singkat kategori',
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kategori Aktif'),
              subtitle: const Text(
                'Menonaktifkan kategori menyembunyikannya dari katalog. Produk di dalam kategori tidak dihapus.',
              ),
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
                      _isEdit ? 'Simpan Perubahan' : 'Tambah Kategori',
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
            'Pilih gambar kategori (opsional)',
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
