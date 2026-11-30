import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const String _tokenKey = 'access_token';
  static const String _registeredUserKey = 'registered_user_data';
  static const String _registeredPassKey = 'registered_user_password';

  /// Simpan accessToken ke SharedPreferences setelah login berhasil
  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  /// Ambil accessToken dari SharedPreferences
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    if (token == null || token.trim().isEmpty) {
      return null;
    }
    return token;
  }

  /// Cek apakah ada token yang tersimpan untuk kebutuhan Auto-Login
  static Future<bool> hasToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  /// Hapus accessToken saat Logout atau sesi berakhir
  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  /// Simpan data akun hasil simulasi Register (POST /users/add)
  /// agar tetap bisa digunakan login di lingkungan mock DummyJSON
  static Future<void> saveRegisteredUser({
    required Map<String, dynamic> userJson,
    required String password,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_registeredUserKey, jsonEncode(userJson));
    await prefs.setString(_registeredPassKey, password);
  }

  /// Ambil data akun hasil Register jika ada
  static Future<Map<String, dynamic>?> getRegisteredUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_registeredUserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getRegisteredPassword() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_registeredPassKey);
  }
}
