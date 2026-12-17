import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../main.dart';
import '../../../models/user.dart';
import '../../../services/api_service.dart';
import '../../../widgets/mola_network_image.dart';
import '../../auth/login_screen.dart';
import '../../auth/register_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../orders/order_history_screen.dart';
import 'edit_profile_screen.dart';
import 'photo_crop_screen.dart';

enum _ProfilePhotoAction { edit, remove }

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  User? user;
  bool isLoading = true;
  bool isGuest = false;
  String? errorMessage;
  bool isUpdatingPhoto = false;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      isLoading = true;
      isGuest = false;
      errorMessage = null;
    });

    final loggedIn = await ApiService.isLoggedIn();
    if (!loggedIn) {
      if (!mounted) return;
      setState(() {
        user = null;
        isGuest = true;
        isLoading = false;
      });
      return;
    }

    try {
      final result = await ApiService.getProfile();
      if (!mounted) return;
      setState(() {
        user = result;
        isGuest = false;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final stillLoggedIn = await ApiService.isLoggedIn();
      setState(() {
        isGuest = !stillLoggedIn;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
        isLoading = false;
      });
    }
  }

  Future<void> _openEditProfile() async {
    if (user == null) return;
    final updated = await Navigator.push<User>(
      context,
      MaterialPageRoute(builder: (_) => EditProfileScreen(user: user!)),
    );
    if (updated != null && mounted) {
      setState(() => user = updated);
    }
  }

  void _openCartAndHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
    );
  }

  void _openLogin() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  Future<void> _openRegister() async {
    final result = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
    );
    if (result != null && mounted) {
      _openLogin();
    }
  }

  Future<void> _onAvatarEditPressed() async {
    if (user == null) return;

    if (user!.image.isEmpty) {
      await _pickAndUpdatePhoto();
      return;
    }

    final action = await showModalBottomSheet<_ProfilePhotoAction>(
      context: context,
      backgroundColor: kCardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Edit Foto'),
                onTap: () => Navigator.pop(ctx, _ProfilePhotoAction.edit),
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: kDangerColor,
                ),
                title: const Text(
                  'Hapus Foto',
                  style: TextStyle(color: kDangerColor),
                ),
                onTap: () => Navigator.pop(ctx, _ProfilePhotoAction.remove),
              ),
            ],
          ),
        ),
      ),
    );

    if (action == null) return;
    if (action == _ProfilePhotoAction.remove) {
      await _confirmRemovePhoto();
      return;
    }

    await _pickAndUpdatePhoto();
  }

  Future<void> _pickAndUpdatePhoto() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked == null || user == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      final croppedBytes = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(
          builder: (_) => PhotoCropScreen(imageBytes: bytes),
        ),
      );
      if (croppedBytes == null || !mounted) return;

      final confirmed = await _confirmPhotoChange(croppedBytes);
      if (confirmed != true || !mounted) return;

      setState(() => isUpdatingPhoto = true);

      final updated = await ApiService.uploadAvatar(
        currentUser: user!,
        imageBytes: croppedBytes,
        imageName: 'avatar.png',
      );
      if (!mounted) return;
      setState(() => user = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto profil berhasil diperbarui')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal memperbarui foto profil: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: kDangerColor,
        ),
      );
    } finally {
      if (mounted) setState(() => isUpdatingPhoto = false);
    }
  }

  Future<bool?> _confirmPhotoChange(Uint8List bytes) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ganti Foto Profil?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: kAccentColor, width: 2),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.memory(bytes, fit: BoxFit.cover),
            ),
            const SizedBox(height: 16),
            const Text(
              'Apakah Anda yakin ingin mengganti foto profil ini?',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Ganti'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRemovePhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Foto Profil?'),
        content: const Text(
          'Apakah Anda yakin ingin menghapus foto profil ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Ya, Hapus',
              style: TextStyle(color: kDangerColor),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || user == null) return;

    setState(() => isUpdatingPhoto = true);
    try {
      final updated = await ApiService.deleteAvatar(currentUser: user!);
      if (!mounted) return;
      setState(() => user = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto profil berhasil dihapus')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal menghapus foto profil: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: kDangerColor,
        ),
      );
    } finally {
      if (mounted) setState(() => isUpdatingPhoto = false);
    }
  }

  Widget _buildAvatar(String image) {
    const fallbackIcon = Icon(Icons.person, size: 42);
    if (image.isEmpty) return fallbackIcon;

    if (image.startsWith('data:image')) {
      final commaIndex = image.indexOf(',');
      if (commaIndex == -1) return fallbackIcon;
      try {
        return Image.memory(
          base64Decode(image.substring(commaIndex + 1)),
          width: 92,
          height: 92,
          fit: BoxFit.cover,
        );
      } catch (_) {
        return fallbackIcon;
      }
    }

    return MolaNetworkImage(
      url: image,
      width: 92,
      height: 92,
      fit: BoxFit.cover,
      fallback: fallbackIcon,
    );
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar Akun'),
        content: const Text('Yakin ingin keluar dari sesi ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar', style: TextStyle(color: kDangerColor)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await ApiService.logout();
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
      (route) => false,
    );
  }

  String _formatGender(String gender) {
    switch (gender.toLowerCase()) {
      case 'male':
        return 'Laki-laki';
      case 'female':
        return 'Perempuan';
      default:
        return gender;
    }
  }

  String _formatBirthDate(User activeUser) {
    if (activeUser.birthDate == '-') return '-';
    if (activeUser.age != null) {
      return '${activeUser.birthDate} (${activeUser.age} tahun)';
    }
    return activeUser.birthDate;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: kAccentColor),
      );
    }

    if (isGuest) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: kCardColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: kAccentColor.withValues(alpha: 0.4),
                  ),
                ),
                child: const Icon(
                  Icons.person_outline,
                  size: 48,
                  color: kAccentColor,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Belum Masuk Akun',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Masuk atau buat akun untuk mengelola profil, keranjang belanja, dan melihat riwayat aktivitas.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, height: 1.5),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _openLogin,
                child: const Text(
                  'Masuk',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _openRegister,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  side: const BorderSide(color: kAccentColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Buat Akun',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (errorMessage != null || user == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                errorMessage ?? 'Gagal memuat profil',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _loadProfile,
                child: const Text('Muat Ulang'),
              ),
              TextButton(
                onPressed: _logout,
                child: const Text(
                  'Keluar',
                  style: TextStyle(color: kDangerColor),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final activeUser = user!;

    return RefreshIndicator(
      color: kAccentColor,
      onRefresh: _loadProfile,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Column(
              children: [
                Stack(
                  children: [
                    Container(
                      width: 92,
                      height: 92,
                      decoration: const BoxDecoration(
                        color: kCardColor,
                        shape: BoxShape.circle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _buildAvatar(activeUser.image),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Tooltip(
                        message: 'Edit Foto Profil',
                        child: Material(
                          color: kAccentColor,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: isUpdatingPhoto
                                ? null
                                : _onAvatarEditPressed,
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: isUpdatingPhoto
                                  ? const Padding(
                                      padding: EdgeInsets.all(9),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: kBgColor,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                      color: kBgColor,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  activeUser.fullName.isEmpty
                      ? activeUser.username
                      : activeUser.fullName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (activeUser.username.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@${activeUser.username}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  activeUser.email,
                  style: const TextStyle(
                    color: kAccentColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: kCardColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'ID #${activeUser.id} â€¢ ${activeUser.role.toUpperCase()}',
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _openEditProfile,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text(
                    'Edit Profil',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openCartAndHistory,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    side: const BorderSide(color: kAccentColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.shopping_cart_outlined, size: 18),
                  label: const Text(
                    'Keranjang',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _sectionCard(
            title: 'Informasi Pribadi',
            children: [
              _infoRow('Nama Lengkap', activeUser.fullName),
              const Divider(height: 22),
              _infoRow('Jenis Kelamin', _formatGender(activeUser.gender)),
              const Divider(height: 22),
              _infoRow('Tanggal Lahir', _formatBirthDate(activeUser)),
            ],
          ),
          const SizedBox(height: 16),
          _sectionCard(
            title: 'Kontak & Alamat',
            children: [
              _infoRow('Email', activeUser.email),
              const Divider(height: 22),
              _infoRow('Telepon', activeUser.phone),
              const Divider(height: 22),
              _infoRow('Alamat', activeUser.address),
            ],
          ),
          const SizedBox(height: 16),
          _sectionCard(
            title: 'Detail Akun',
            children: [
              _infoRow(
                'Username',
                activeUser.username.isEmpty ? '-' : '@${activeUser.username}',
              ),
              const Divider(height: 22),
              _infoRow('ID Pengguna', '#${activeUser.id}'),
              const Divider(height: 22),
              _infoRow('Role', activeUser.role),
            ],
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _logout,
            style: ElevatedButton.styleFrom(
              backgroundColor: kDangerColor,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text(
              'Keluar Akun',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: kAccentColor,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey)),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value.isEmpty ? '-' : value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
