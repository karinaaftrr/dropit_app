import 'package:flutter/material.dart';
import '../../../main.dart';
import '../../../models/user.dart';
import '../../../services/api_service.dart';

class EditProfileScreen extends StatefulWidget {
  final User user;

  const EditProfileScreen({super.key, required this.user});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController firstNameController;
  late final TextEditingController lastNameController;
  late final TextEditingController emailController;
  late final TextEditingController phoneController;
  late final TextEditingController birthDateController;
  late final TextEditingController addressController;
  late final TextEditingController cityController;
  late final TextEditingController provinceController;
  late final TextEditingController postalCodeController;

  late String selectedGender;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    firstNameController = TextEditingController(text: u.firstName);
    lastNameController = TextEditingController(text: u.lastName);
    emailController = TextEditingController(text: u.email);
    phoneController = TextEditingController(
      text: u.phone == '-' ? '' : u.phone,
    );
    birthDateController = TextEditingController(
      text: u.birthDate == '-' ? '' : u.birthDate,
    );
    addressController = TextEditingController(
      text: u.streetAddress.isNotEmpty
          ? u.streetAddress
          : (u.address == '-' ? '' : u.address),
    );
    cityController = TextEditingController(text: u.city);
    provinceController = TextEditingController(text: u.province);
    postalCodeController = TextEditingController(text: u.postalCode);

    final normalizedGender = u.gender.toLowerCase();
    if (normalizedGender == 'male' || normalizedGender == 'female') {
      selectedGender = normalizedGender;
    } else {
      selectedGender = '-';
    }
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    birthDateController.dispose();
    addressController.dispose();
    cityController.dispose();
    provinceController.dispose();
    postalCodeController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    DateTime initial = DateTime(2000, 1, 1);
    final parsed = DateTime.tryParse(birthDateController.text.trim());
    if (parsed != null) {
      initial = parsed;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920),
      lastDate: now,
    );

    if (picked != null) {
      final month = picked.month.toString().padLeft(2, '0');
      final day = picked.day.toString().padLeft(2, '0');
      birthDateController.text = '${picked.year}-$month-$day';
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isSaving = true);

    try {
      final updated = await ApiService.updateProfile(
        currentUser: widget.user,
        firstName: firstNameController.text,
        lastName: lastNameController.text,
        email: emailController.text,
        phone: phoneController.text,
        gender: selectedGender,
        birthDate: birthDateController.text,
        address: addressController.text,
        city: cityController.text,
        province: provinceController.text,
        postalCode: postalCodeController.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil diperbarui')),
      );
      Navigator.pop(context, updated);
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
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profil')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _buildLabel('Nama Depan'),
            TextFormField(
              controller: firstNameController,
              decoration: const InputDecoration(hintText: 'Masukkan nama depan'),
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'Nama depan wajib diisi'
                  : null,
            ),
            const SizedBox(height: 16),
            _buildLabel('Nama Belakang'),
            TextFormField(
              controller: lastNameController,
              decoration: const InputDecoration(
                hintText: 'Masukkan nama belakang',
              ),
            ),
            const SizedBox(height: 16),
            _buildLabel('Email'),
            TextFormField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(hintText: 'Masukkan email'),
              validator: (val) {
                final text = val?.trim() ?? '';
                if (text.isEmpty) return 'Email wajib diisi';
                if (!text.contains('@')) return 'Format email tidak valid';
                return null;
              },
            ),
            const SizedBox(height: 16),
            _buildLabel('Telepon'),
            TextFormField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(hintText: 'Masukkan nomor telepon'),
            ),
            const SizedBox(height: 16),
            _buildLabel('Jenis Kelamin'),
            DropdownButtonFormField<String>(
              initialValue: selectedGender,
              dropdownColor: kCardColor,
              items: const [
                DropdownMenuItem(value: 'male', child: Text('Laki-laki')),
                DropdownMenuItem(value: 'female', child: Text('Perempuan')),
                DropdownMenuItem(value: '-', child: Text('Tidak ditentukan')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => selectedGender = val);
              },
            ),
            const SizedBox(height: 16),
            _buildLabel('Tanggal Lahir'),
            TextFormField(
              controller: birthDateController,
              decoration: InputDecoration(
                hintText: 'YYYY-MM-DD',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.calendar_today_outlined),
                  onPressed: _pickBirthDate,
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildLabel('Alamat'),
            TextFormField(
              controller: addressController,
              maxLines: 2,
              decoration: const InputDecoration(hintText: 'Masukkan alamat lengkap'),
            ),
            const SizedBox(height: 16),
            _buildLabel('Kota'),
            TextFormField(
              controller: cityController,
              decoration: const InputDecoration(hintText: 'Masukkan kota'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('Provinsi'),
                      TextFormField(
                        controller: provinceController,
                        decoration: const InputDecoration(
                          hintText: 'Masukkan provinsi',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('Kode Pos'),
                      TextFormField(
                        controller: postalCodeController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: '12345'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            ElevatedButton(
              onPressed: isSaving ? null : _saveProfile,
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kBgColor,
                      ),
                    )
                  : const Text(
                      'Simpan Perubahan',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w500)),
    );
  }
}
