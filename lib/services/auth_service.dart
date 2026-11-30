import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/user_profile.dart';
import 'token_storage.dart';

class AuthService {
  /// Login pengguna menggunakan POST /auth/login
  /// Mengirim username & password untuk mendapatkan accessToken,
  /// lalu menyimpannya ke SharedPreferences melalui TokenStorage.
  static Future<UserProfile> login({
    required String username,
    required String password,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/auth/login');

    final response = await http.post(
      uri,
      headers: ApiConfig.headers(),
      body: jsonEncode({
        'username': username.trim(),
        'password': password,
        'expiresInMins': 60,
      }),
    );

    final Map<String, dynamic> data = _tryDecodeJson(response.body);

    if (response.statusCode == 200) {
      final accessToken =
          (data['accessToken'] ?? data['token'] ?? '').toString();
      if (accessToken.isEmpty) {
        throw Exception('Token tidak ditemukan pada respons server.');
      }

      await TokenStorage.saveToken(accessToken);
      return UserProfile.fromJson(data);
    }

    // Fallback untuk akun yang baru didaftarkan lewat fitur Register (POST /users/add),
    // karena DummyJSON tidak menyimpan user baru secara permanen di database /auth/login.
    final registeredUser = await TokenStorage.getRegisteredUser();
    final registeredPass = await TokenStorage.getRegisteredPassword();
    if (registeredUser != null &&
        registeredUser['username']?.toString().toLowerCase() ==
            username.trim().toLowerCase() &&
        registeredPass == password) {
      final simulatedToken =
          'registered_local_token_${registeredUser['id'] ?? 999}';
      await TokenStorage.saveToken(simulatedToken);
      return UserProfile.fromJson(registeredUser);
    }

    final errorMessage =
        data['message']?.toString() ??
        'Login gagal (HTTP ${response.statusCode}). Periksa username dan password.';
    throw Exception(errorMessage);
  }

  /// Registrasi pengguna baru menggunakan POST /users/add ke DummyJSON
  static Future<UserProfile> register({
    required String firstName,
    required String lastName,
    required String username,
    required String email,
    required String password,
    String gender = 'male',
    String phone = '',
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/users/add');

    final payload = {
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'username': username.trim(),
      'email': email.trim(),
      'password': password,
      'gender': gender,
      'phone': phone.trim().isEmpty ? '-' : phone.trim(),
      'image': 'https://dummyjson.com/icon/${username.trim()}/128',
    };

    final response = await http.post(
      uri,
      headers: ApiConfig.headers(),
      body: jsonEncode(payload),
    );

    final Map<String, dynamic> data = _tryDecodeJson(response.body);

    if (response.statusCode == 200 || response.statusCode == 201) {
      await TokenStorage.saveRegisteredUser(
        userJson: data,
        password: password,
      );
      return UserProfile.fromJson(data);
    }

    final errorMessage =
        data['message']?.toString() ??
        'Registrasi gagal (HTTP ${response.statusCode}).';
    throw Exception(errorMessage);
  }

  /// Ambil profil pengguna yang sedang login menggunakan GET /auth/me
  /// dengan menyertakan accessToken dari SharedPreferences pada header Authorization.
  static Future<UserProfile> getCurrentUser() async {
    final token = await TokenStorage.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Sesi tidak ditemukan. Silakan login terlebih dahulu.');
    }

    final uri = Uri.parse('${ApiConfig.baseUrl}/auth/me');
    final response = await http.get(
      uri,
      headers: ApiConfig.headers(bearerToken: token),
    );

    final Map<String, dynamic> data = _tryDecodeJson(response.body);

    if (response.statusCode == 200) {
      return UserProfile.fromJson(data);
    }

    // Jika login menggunakan akun hasil Register (/users/add)
    if (token.startsWith('registered_local_token_')) {
      final registeredUser = await TokenStorage.getRegisteredUser();
      if (registeredUser != null) {
        return UserProfile.fromJson(registeredUser);
      }
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      await TokenStorage.clearToken();
      throw Exception('Sesi telah berakhir. Silakan login kembali.');
    }

    final errorMessage =
        data['message']?.toString() ??
        'Gagal memuat profil pengguna (HTTP ${response.statusCode}).';
    throw Exception(errorMessage);
  }

  /// Logout: hapus token dari SharedPreferences
  static Future<void> logout() async {
    await TokenStorage.clearToken();
  }

  static Map<String, dynamic> _tryDecodeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return {};
    } catch (_) {
      return {};
    }
  }
}
