import 'package:flutter/material.dart';
import '../../../main.dart';
import '../../../models/user.dart';
import '../../../services/api_service.dart';

class ChangePasswordScreen extends StatefulWidget {
  final User user;

  const ChangePasswordScreen({super.key, required this.user});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  final currentPasswordController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool hideCurrent = true;
  bool hideNew = true;
  bool hideConfirm = true;
  bool isSaving = false;

  @override
  void dispose() {
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isSaving = true);

    try {
      await ApiService.changePassword(
        currentUser: widget.user,
        currentPassword: currentPasswordController.text,
        newPassword: newPasswordController.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kata sandi berhasil diperbarui')),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Ubah Kata Sandi')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Perbarui kata sandi akun Anda melalui API. Gunakan kata sandi baru saat login berikutnya.',
              style: TextStyle(color: Colors.grey, height: 1.4),
            ),
            const SizedBox(height: 24),
            const Text('Kata Sandi Saat Ini'),
            const SizedBox(height: 8),
            TextFormField(
              controller: currentPasswordController,
              obscureText: hideCurrent,
              decoration: InputDecoration(
                hintText: 'Masukkan kata sandi saat ini',
                suffixIcon: IconButton(
                  icon: Icon(
                    hideCurrent ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => hideCurrent = !hideCurrent),
                ),
              ),
              validator: (val) => (val == null || val.isEmpty)
                  ? 'Kata sandi saat ini wajib diisi'
                  : null,
            ),
            const SizedBox(height: 16),
            const Text('Kata Sandi Baru'),
            const SizedBox(height: 8),
            TextFormField(
              controller: newPasswordController,
              obscureText: hideNew,
              decoration: InputDecoration(
                hintText: 'Minimal 4 karakter',
                suffixIcon: IconButton(
                  icon: Icon(
                    hideNew ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => hideNew = !hideNew),
                ),
              ),
              validator: (val) {
                if (val == null || val.length < 4) {
                  return 'Kata sandi baru minimal 4 karakter';
                }
                if (val == currentPasswordController.text) {
                  return 'Kata sandi baru harus berbeda dari sebelumnya';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            const Text('Konfirmasi Kata Sandi Baru'),
            const SizedBox(height: 8),
            TextFormField(
              controller: confirmPasswordController,
              obscureText: hideConfirm,
              decoration: InputDecoration(
                hintText: 'Ulangi kata sandi baru',
                suffixIcon: IconButton(
                  icon: Icon(
                    hideConfirm ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => hideConfirm = !hideConfirm),
                ),
              ),
              validator: (val) {
                if (val != newPasswordController.text) {
                  return 'Konfirmasi kata sandi tidak cocok';
                }
                return null;
              },
            ),
            const SizedBox(height: 28),
            ElevatedButton(
              onPressed: isSaving ? null : _submit,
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
                      'Simpan Kata Sandi',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
