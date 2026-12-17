import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/activity_history.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/purchase_transaction.dart';
import '../models/tracked_user.dart';
import '../models/user.dart';

class ApiService {
  static const String baseUrl = 'https://mola.forloop.my.id/api';
  static const String apiKey = 'moL@-2026';
  static const String _adminProductOverridesKey =
      'dropit_admin_product_overrides';
  static const String _adminCategoryOverridesKey =
      'dropit_admin_category_overrides';

  static List<Order> orders = [];

  static Future<Map<String, String>> _headers({
    bool includeAuth = true,
    bool jsonContentType = true,
  }) async {
    final token = includeAuth ? await getToken() : null;
    return {
      'Accept': 'application/json',
      'api-key': apiKey,
      if (jsonContentType) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  static Future<int> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('user_id') ?? 1;
  }

  static Future<String> getUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('user_role') ?? 'customer';
  }

  static Future<User?> getCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cached_user');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return User.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  static Future<void> _saveUserSession(
    SharedPreferences prefs,
    User user, {
    String? token,
    String? password,
  }) async {
    if (token != null) {
      await prefs.setString('access_token', token);
    }
    await prefs.setInt('user_id', user.id);
    await prefs.setString('user_role', user.role);
    await prefs.setString('cached_user', jsonEncode(user.toJson()));
    if (password != null) {
      await prefs.setString('session_password', password);
    }
  }

  static Future<void> logout() async {
    final token = await getToken();
    if (token != null && token.isNotEmpty) {
      try {
        await http.post(
          Uri.parse('$baseUrl/logout'),
          headers: await _headers(),
        );
      } catch (_) {
        // Tetap bersihkan sesi lokal jika server tidak terjangkau atau token sudah kedaluwarsa.
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('user_id');
    await prefs.remove('user_role');
    await prefs.remove('cached_user');
    await prefs.remove('session_password');
    await prefs.remove('local_user');
    await prefs.remove('local_password');
    orders.clear();
  }

  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.trim().isNotEmpty;
  }

  /// Autentikasi pengguna/admin melalui POST /login dengan email dan password.
  static Future<User> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/login'),
      headers: await _headers(includeAuth: false),
      body: jsonEncode({'email': email.trim(), 'password': password}),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final payload = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final token = (payload['token'] ?? payload['accessToken'] ?? '')
          .toString()
          .trim();

      if (token.isEmpty) {
        throw Exception('Token login tidak ditemukan dari server');
      }

      final userJson = payload['user'] is Map<String, dynamic>
          ? payload['user'] as Map<String, dynamic>
          : payload;
      final user = User.fromJson(userJson);

      final prefs = await SharedPreferences.getInstance();
      await _saveUserSession(prefs, user, token: token, password: password);
      await upsertTrackedUser(user, incrementLogin: true);
      await recordSuccessfulLogin(userId: user.id, user: user);
      return user;
    }

    throw Exception(
      _extractErrorMessage(response, 'Email atau kata sandi salah'),
    );
  }

  /// Registrasi pengguna baru melalui POST /register.
  static Future<void> register(
    String fullName,
    String email,
    String password, {
    String? phone,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/register'),
      headers: await _headers(includeAuth: false),
      body: jsonEncode({
        'name': fullName.trim(),
        'email': email.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'password': password,
        'password_confirmation': password,
      }),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(_extractErrorMessage(response, 'Registrasi gagal'));
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final payload = decoded['data'] is Map<String, dynamic>
            ? decoded['data'] as Map<String, dynamic>
            : decoded;
        final userJson = payload['user'] is Map<String, dynamic>
            ? payload['user'] as Map<String, dynamic>
            : payload;
        final registered = User.fromJson(userJson);
        if (registered.email.isNotEmpty) {
          await upsertTrackedUser(registered, incrementLogin: false);
        }
      }
    } catch (_) {
      // Tetap lanjut jika respons registrasi server tidak menyertakan payload user.
    }
  }

  /// Mengambil data profil pengguna aktif melalui GET /profile.
  static Future<User> getProfile() async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.get(
      Uri.parse('$baseUrl/profile'),
      headers: await _headers(jsonContentType: false),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final payload = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final user = User.fromJson(payload);

      final prefs = await SharedPreferences.getInstance();
      await _saveUserSession(prefs, user);
      await upsertTrackedUser(user, incrementLogin: false);
      return user;
    }

    if (response.statusCode == 401) {
      await logout();
      throw Exception('Sesi berakhir, silakan login ulang');
    }

    throw Exception(_extractErrorMessage(response, 'Gagal memuat profil'));
  }

  static String _extractErrorMessage(http.Response response, String fallback) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final errors = decoded['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final firstError = errors.values.first;
          if (firstError is List && firstError.isNotEmpty) {
            return firstError.first.toString();
          }
          if (firstError != null) {
            return firstError.toString();
          }
        }
        if (decoded['message'] != null &&
            decoded['message'].toString().trim().isNotEmpty) {
          return decoded['message'].toString();
        }
      }
    } catch (_) {}
    return fallback;
  }

  /// Upload avatar pengguna melalui POST /profile/avatar (multipart field: avatar).
  static Future<User> uploadAvatar({
    required User currentUser,
    required Uint8List imageBytes,
    required String imageName,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await _sendMultipart(
      method: 'POST',
      uri: Uri.parse('$baseUrl/profile/avatar'),
      fields: const {},
      imageBytes: imageBytes,
      imageName: imageName,
      fileField: 'avatar',
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final rawUrl = (data['avatar_url'] ?? data['avatar'] ?? '')
          .toString()
          .trim();
      final resolvedUrl =
          rawUrl.isEmpty ||
              rawUrl.startsWith('http://') ||
              rawUrl.startsWith('https://')
          ? rawUrl
          : 'https://mola.forloop.my.id/storage/$rawUrl';
      final updated = currentUser.copyWith(image: resolvedUrl);
      final prefs = await SharedPreferences.getInstance();
      await _saveUserSession(prefs, updated);
      await upsertTrackedUser(updated, incrementLogin: false);
      return updated;
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal mengunggah foto profil'),
    );
  }

  /// Menghapus foto profil pengguna melalui DELETE /profile/avatar.
  static Future<User> deleteAvatar({required User currentUser}) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.delete(
      Uri.parse('$baseUrl/profile/avatar'),
      headers: await _headers(jsonContentType: false),
    );

    if (response.statusCode == 200) {
      final updated = currentUser.copyWith(image: '');
      final prefs = await SharedPreferences.getInstance();
      await _saveUserSession(prefs, updated);
      await upsertTrackedUser(updated, incrementLogin: false);
      return updated;
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal menghapus foto profil'),
    );
  }

  /// Memperbarui data profil pengguna melalui PUT /profile.
  static Future<User> updateProfile({
    required User currentUser,
    required String firstName,
    required String lastName,
    String username = '',
    required String email,
    required String phone,
    required String gender,
    required String birthDate,
    required String address,
    String city = '',
    String province = '',
    String postalCode = '',
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final combinedName = '$firstName $lastName'.trim();
    final trimmedPhone = phone.trim();
    final trimmedGender = gender.trim();
    final trimmedBirthDate = birthDate.trim();
    final trimmedAddress = address.trim();
    final trimmedCity = city.trim();
    final trimmedProvince = province.trim();
    final trimmedPostal = postalCode.trim();

    final payload = <String, dynamic>{
      if (combinedName.isNotEmpty) 'name': combinedName,
      if (combinedName.isNotEmpty) 'full_name': combinedName,
      if (email.trim().isNotEmpty) 'email': email.trim(),
      'phone': trimmedPhone.isEmpty || trimmedPhone == '-'
          ? null
          : trimmedPhone,
      'gender': (trimmedGender == 'male' || trimmedGender == 'female')
          ? trimmedGender
          : null,
      'birth_date': trimmedBirthDate.isEmpty || trimmedBirthDate == '-'
          ? null
          : trimmedBirthDate,
      'address': trimmedAddress.isEmpty || trimmedAddress == '-'
          ? null
          : trimmedAddress,
      'city': trimmedCity.isEmpty || trimmedCity == '-' ? null : trimmedCity,
      'province': trimmedProvince.isEmpty || trimmedProvince == '-'
          ? null
          : trimmedProvince,
      'postal_code': trimmedPostal.isEmpty || trimmedPostal == '-'
          ? null
          : trimmedPostal,
    };

    final response = await http.put(
      Uri.parse('$baseUrl/profile'),
      headers: await _headers(),
      body: jsonEncode(payload),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final updated = User.fromJson(data);
      final prefs = await SharedPreferences.getInstance();
      await _saveUserSession(prefs, updated);
      await upsertTrackedUser(updated, incrementLogin: false);
      return updated;
    }

    throw Exception(_extractErrorMessage(response, 'Gagal memperbarui profil'));
  }

  /// Mengubah kata sandi (menunggu dukungan endpoint khusus dari API).
  static Future<void> changePassword({
    required User currentUser,
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    if (newPassword.length < 8) {
      throw Exception('Kata sandi baru minimal 8 karakter');
    }

    throw Exception('Endpoint ubah kata sandi belum tersedia di Mola API');
  }

  static Future<http.Response> _sendMultipart({
    required String method,
    required Uri uri,
    required Map<String, String> fields,
    Uint8List? imageBytes,
    String? imageName,
    String fileField = 'image',
  }) async {
    Future<http.Response> sendWith(
      String httpMethod, {
      bool spoofPut = false,
    }) async {
      final request = http.MultipartRequest(httpMethod, uri);
      request.headers.addAll(await _headers(jsonContentType: false));
      request.fields.addAll(fields);
      if (spoofPut) {
        request.fields['_method'] = 'PUT';
      }
      if (imageBytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            fileField,
            imageBytes,
            filename: (imageName != null && imageName.trim().isNotEmpty)
                ? imageName.trim()
                : 'upload.jpg',
          ),
        );
      }
      final streamed = await request.send();
      return http.Response.fromStream(streamed);
    }

    if (method.toUpperCase() == 'PUT') {
      final res = await sendWith('POST', spoofPut: true);
      if (res.statusCode == 405) {
        return sendWith('PUT');
      }
      return res;
    }
    return sendWith(method.toUpperCase());
  }

  static Future<Map<String, dynamic>> _readAdminOverrides(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw);
    return decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};
  }

  static Future<void> _saveCategoryOverride(Category category) async {
    final prefs = await SharedPreferences.getInstance();
    final overrides = await _readAdminOverrides(_adminCategoryOverridesKey);
    overrides[category.id.toString()] = category.toJson();
    await prefs.setString(_adminCategoryOverridesKey, jsonEncode(overrides));
  }

  static Future<void> _saveProductOverride(Product product) async {
    final prefs = await SharedPreferences.getInstance();
    final overrides = await _readAdminOverrides(_adminProductOverridesKey);
    overrides[product.id.toString()] = product.toJson();
    await prefs.setString(_adminProductOverridesKey, jsonEncode(overrides));
  }

  static Future<void> _removeAdminOverride(String key, int id) async {
    final prefs = await SharedPreferences.getInstance();
    final overrides = await _readAdminOverrides(key);
    overrides.remove(id.toString());
    await prefs.setString(key, jsonEncode(overrides));
  }

  /// Mengambil kategori untuk pengelolaan dan katalog.
  static Future<List<Category>> getCategories() async {
    final headers = await _headers(includeAuth: false, jsonContentType: false);
    final List<Category> all = [];
    int page = 1;
    int lastPage = 1;

    do {
      final response = await http.get(
        Uri.parse('$baseUrl/categories?page=$page'),
        headers: headers,
      );
      if (response.statusCode != 200) {
        throw Exception(
          _extractErrorMessage(response, 'Gagal memuat kategori'),
        );
      }
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawList = (decoded['data'] ?? []) as List;
      all.addAll(
        rawList.whereType<Map<String, dynamic>>().map(Category.fromJson),
      );
      final pagination = decoded['pagination'];
      if (pagination is Map<String, dynamic>) {
        lastPage = (pagination['last_page'] as num? ?? 1).toInt();
      }
      page++;
    } while (page <= lastPage && page <= 10);

    final overrides = await _readAdminOverrides(_adminCategoryOverridesKey);
    for (final entry in overrides.entries) {
      final override = Map<String, dynamic>.from(entry.value as Map);
      final index = all.indexWhere(
        (category) => category.id.toString() == entry.key,
      );
      if (index >= 0) {
        all[index] = Category.fromJson({...all[index].toJson(), ...override});
      } else {
        all.add(Category.fromJson(override));
      }
    }
    return all;
  }

  static Future<Category> getCategoryDetail(int id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/categories/$id'),
      headers: await _headers(includeAuth: false, jsonContentType: false),
    );
    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final category = Category.fromJson(data);
      await _saveCategoryOverride(category);
      return category;
    }
    throw Exception(
      _extractErrorMessage(response, 'Gagal memuat detail kategori'),
    );
  }

  /// Membuat kategori baru melalui POST /categories (khusus admin).
  static Future<Category> createCategory({
    required String name,
    String? slug,
    String? description,
    bool isActive = true,
    Uint8List? imageBytes,
    String? imageName,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final trimmedSlug = slug?.trim() ?? '';
    final trimmedDesc = description?.trim() ?? '';

    final http.Response response;
    if (imageBytes != null) {
      response = await _sendMultipart(
        method: 'POST',
        uri: Uri.parse('$baseUrl/categories'),
        fields: {
          'name': name.trim(),
          if (trimmedSlug.isNotEmpty) 'slug': trimmedSlug,
          if (trimmedDesc.isNotEmpty) 'description': trimmedDesc,
          'is_active': isActive ? '1' : '0',
        },
        imageBytes: imageBytes,
        imageName: imageName,
      );
    } else {
      response = await http.post(
        Uri.parse('$baseUrl/categories'),
        headers: await _headers(),
        body: jsonEncode({
          'name': name.trim(),
          if (trimmedSlug.isNotEmpty) 'slug': trimmedSlug,
          if (trimmedDesc.isNotEmpty) 'description': trimmedDesc,
          'is_active': isActive,
        }),
      );
    }

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final category = Category.fromJson(data);
      await _saveCategoryOverride(category);
      return category;
    }

    throw Exception(_extractErrorMessage(response, 'Gagal menambah kategori'));
  }

  /// Memperbarui kategori melalui PUT /categories/{id} (khusus admin).
  static Future<Category> updateCategory({
    required int id,
    required String name,
    String? slug,
    String? description,
    bool isActive = true,
    Uint8List? imageBytes,
    String? imageName,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final trimmedSlug = slug?.trim() ?? '';
    final trimmedDesc = description?.trim() ?? '';

    final http.Response response;
    if (imageBytes != null) {
      response = await _sendMultipart(
        method: 'PUT',
        uri: Uri.parse('$baseUrl/categories/$id'),
        fields: {
          'name': name.trim(),
          if (trimmedSlug.isNotEmpty) 'slug': trimmedSlug,
          'description': trimmedDesc,
          'is_active': isActive ? '1' : '0',
        },
        imageBytes: imageBytes,
        imageName: imageName,
      );
    } else {
      response = await http.put(
        Uri.parse('$baseUrl/categories/$id'),
        headers: await _headers(),
        body: jsonEncode({
          'name': name.trim(),
          if (trimmedSlug.isNotEmpty) 'slug': trimmedSlug,
          'description': trimmedDesc.isEmpty ? null : trimmedDesc,
          'is_active': isActive,
        }),
      );
    }

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final category = Category.fromJson({
        ...data,
        'id': id,
        'name': name.trim(),
        'slug': slug?.trim() ?? '',
        'description': trimmedDesc,
        'is_active': isActive,
      });
      await _saveCategoryOverride(category);
      return category;
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal memperbarui kategori'),
    );
  }

  /// Menghapus kategori melalui DELETE /categories/{id} (khusus admin).
  static Future<void> deleteCategory(int id) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.delete(
      Uri.parse('$baseUrl/categories/$id'),
      headers: await _headers(jsonContentType: false),
    );

    if (response.statusCode == 200) {
      await _removeAdminOverride(_adminCategoryOverridesKey, id);
      return;
    }
    throw Exception(_extractErrorMessage(response, 'Gagal menghapus kategori'));
  }

  static Future<List<Product>> getProducts({
    String search = '',
    int? categoryId,
  }) async {
    final trimmed = search.trim();
    final headers = await _headers(includeAuth: false, jsonContentType: false);
    final List<Product> all = [];
    int page = 1;
    int lastPage = 1;

    do {
      final Uri uri;
      if (trimmed.length >= 2) {
        final params = {
          'keyword': trimmed,
          'page': '$page',
          if (categoryId != null) 'category_id': '$categoryId',
        };
        uri = Uri.parse('$baseUrl/products/search')
            .replace(queryParameters: params);
      } else if (trimmed.isNotEmpty) {
        final params = {
          'search': trimmed,
          'page': '$page',
          if (categoryId != null) 'category_id': '$categoryId',
        };
        uri = Uri.parse('$baseUrl/products').replace(queryParameters: params);
      } else if (categoryId != null) {
        uri = Uri.parse('$baseUrl/products/category/$categoryId?page=$page');
      } else {
        uri = Uri.parse('$baseUrl/products?page=$page');
      }

      final response = await http.get(uri, headers: headers);
      if (response.statusCode != 200) {
        throw Exception(_extractErrorMessage(response, 'Gagal memuat produk'));
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawList = (decoded['data'] ?? decoded['products'] ?? []) as List;
      all.addAll(
        rawList.whereType<Map<String, dynamic>>().map(Product.fromJson),
      );
      final pagination = decoded['pagination'];
      if (pagination is Map<String, dynamic>) {
        lastPage = (pagination['last_page'] as num? ?? 1).toInt();
      }
      page++;
    } while (page <= lastPage && page <= 10);

    final overrides = await _readAdminOverrides(_adminProductOverridesKey);
    for (final entry in overrides.entries) {
      final override = Map<String, dynamic>.from(entry.value as Map);
      final index = all.indexWhere(
        (product) => product.id.toString() == entry.key,
      );
      if (index >= 0) {
        all[index] = Product.fromJson({...all[index].toJson(), ...override});
      } else {
        all.add(Product.fromJson(override));
      }
    }
    return all;
  }

  static Future<Product> getProductDetail(int id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/products/$id'),
      headers: await _headers(includeAuth: false, jsonContentType: false),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final product = Product.fromJson(data);
      final overrides = await _readAdminOverrides(_adminProductOverridesKey);
      final override = overrides[id.toString()];
      if (override is Map) {
        return Product.fromJson({
          ...product.toJson(),
          ...Map<String, dynamic>.from(override),
        });
      }
      return product;
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal memuat detail produk'),
    );
  }

  /// Membuat produk baru melalui POST /products (khusus admin).
  static Future<Product> createProduct({
    int? categoryId,
    required String name,
    String? slug,
    required String sku,
    String? description,
    required double price,
    required int stock,
    double? weight,
    bool isActive = true,
    Uint8List? imageBytes,
    String? imageName,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final trimmedSlug = slug?.trim() ?? '';
    final trimmedDesc = description?.trim() ?? '';

    final http.Response response;
    if (imageBytes != null) {
      response = await _sendMultipart(
        method: 'POST',
        uri: Uri.parse('$baseUrl/products'),
        fields: {
          if (categoryId != null) 'category_id': '$categoryId',
          'name': name.trim(),
          if (trimmedSlug.isNotEmpty) 'slug': trimmedSlug,
          'sku': sku.trim(),
          if (trimmedDesc.isNotEmpty) 'description': trimmedDesc,
          'price': '$price',
          'stock': '$stock',
          if (weight != null) 'weight': '$weight',
          'is_active': isActive ? '1' : '0',
        },
        imageBytes: imageBytes,
        imageName: imageName,
      );
    } else {
      response = await http.post(
        Uri.parse('$baseUrl/products'),
        headers: await _headers(),
        body: jsonEncode({
          'category_id': ?categoryId,
          'name': name.trim(),
          if (trimmedSlug.isNotEmpty) 'slug': trimmedSlug,
          'sku': sku.trim(),
          if (trimmedDesc.isNotEmpty) 'description': trimmedDesc,
          'price': price,
          'stock': stock,
          'weight': ?weight,
          'is_active': isActive,
        }),
      );
    }

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final product = Product.fromJson(data);
      await _saveProductOverride(product);
      return product;
    }

    throw Exception(_extractErrorMessage(response, 'Gagal menambah produk'));
  }

  /// Memperbarui produk melalui PUT /products/{id} (khusus admin).
  static Future<Product> updateProduct({
    required int id,
    int? categoryId,
    required String name,
    String? slug,
    required String sku,
    String? description,
    required double price,
    required int stock,
    double? weight,
    bool isActive = true,
    Uint8List? imageBytes,
    String? imageName,
    String? existingThumbnail,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final trimmedSlug = slug?.trim() ?? '';
    final trimmedDesc = description?.trim() ?? '';

    final http.Response response;
    if (imageBytes != null) {
      response = await _sendMultipart(
        method: 'PUT',
        uri: Uri.parse('$baseUrl/products/$id'),
        fields: {
          if (categoryId != null) 'category_id': '$categoryId',
          'name': name.trim(),
          if (trimmedSlug.isNotEmpty) 'slug': trimmedSlug,
          'sku': sku.trim(),
          'description': trimmedDesc,
          'price': '$price',
          'stock': '$stock',
          if (weight != null) 'weight': '$weight',
          'is_active': isActive ? '1' : '0',
        },
        imageBytes: imageBytes,
        imageName: imageName,
      );
    } else {
      response = await http.put(
        Uri.parse('$baseUrl/products/$id'),
        headers: await _headers(),
        body: jsonEncode({
          'category_id': categoryId,
          'name': name.trim(),
          if (trimmedSlug.isNotEmpty) 'slug': trimmedSlug,
          'sku': sku.trim(),
          'description': trimmedDesc.isEmpty ? null : trimmedDesc,
          'price': price,
          'stock': stock,
          'weight': weight,
          'is_active': isActive,
        }),
      );
    }

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      final product = Product.fromJson({
        ...data,
        'id': id,
        if (!data.containsKey('image_url') &&
            !data.containsKey('image') &&
            !data.containsKey('thumbnail') &&
            existingThumbnail != null &&
            existingThumbnail.isNotEmpty)
          'image_url': existingThumbnail,
        'category_id': categoryId,
        'name': name.trim(),
        'slug': slug?.trim() ?? '',
        'sku': sku.trim(),
        'description': trimmedDesc,
        'price': price,
        'stock': stock,
        'weight': weight,
        'is_active': isActive,
      });
      await _saveProductOverride(product);
      return product;
    }

    throw Exception(_extractErrorMessage(response, 'Gagal memperbarui produk'));
  }

  /// Menghapus produk melalui DELETE /products/{id} (khusus admin).
  static Future<void> deleteProduct(int id) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.delete(
      Uri.parse('$baseUrl/products/$id'),
      headers: await _headers(jsonContentType: false),
    );

    if (response.statusCode == 200) {
      await _removeAdminOverride(_adminProductOverridesKey, id);
      return;
    }
    throw Exception(_extractErrorMessage(response, 'Gagal menghapus produk'));
  }

  static List<Order> _parseCartItems(Map<String, dynamic> decoded) {
    final data = decoded['data'] is Map<String, dynamic>
        ? decoded['data'] as Map<String, dynamic>
        : decoded;
    final rawItems = (data['items'] ?? []) as List;
    final parsed = rawItems
        .whereType<Map<String, dynamic>>()
        .map(Order.fromMolaCartItem)
        .toList();
    orders = parsed;
    return parsed;
  }

  /// Mengambil keranjang aktif melalui GET /cart.
  static Future<List<Order>> getOrders({bool refresh = true}) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.get(
      Uri.parse('$baseUrl/cart'),
      headers: await _headers(jsonContentType: false),
    );

    if (response.statusCode == 200) {
      return _parseCartItems(jsonDecode(response.body) as Map<String, dynamic>);
    }

    if (response.statusCode == 401) {
      await logout();
      throw Exception('Sesi berakhir, silakan login ulang');
    }

    throw Exception(_extractErrorMessage(response, 'Gagal memuat keranjang'));
  }

  /// Menambahkan produk ke keranjang melalui POST /cart/items.
  static Future<List<Order>> buyProduct(Product product, int quantity) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.post(
      Uri.parse('$baseUrl/cart/items'),
      headers: await _headers(),
      body: jsonEncode({'product_id': product.id, 'quantity': quantity}),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return _parseCartItems(jsonDecode(response.body) as Map<String, dynamic>);
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal menambahkan ke keranjang'),
    );
  }

  /// Memperbarui kuantitas item keranjang melalui PUT /cart/items/{id}.
  static Future<List<Order>> updateOrderQuantity(
    Order order,
    int newQuantity,
  ) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.put(
      Uri.parse('$baseUrl/cart/items/${order.id}'),
      headers: await _headers(),
      body: jsonEncode({'quantity': newQuantity}),
    );

    if (response.statusCode == 200) {
      return _parseCartItems(jsonDecode(response.body) as Map<String, dynamic>);
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal mengubah jumlah item'),
    );
  }

  /// Menghapus satu item dari keranjang melalui DELETE /cart/items/{id}.
  static Future<List<Order>> deleteOrder(int cartItemId) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.delete(
      Uri.parse('$baseUrl/cart/items/$cartItemId'),
      headers: await _headers(jsonContentType: false),
    );

    if (response.statusCode == 200) {
      return _parseCartItems(jsonDecode(response.body) as Map<String, dynamic>);
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal menghapus item dari keranjang'),
    );
  }

  /// Mengosongkan seluruh item keranjang melalui DELETE /cart.
  static Future<List<Order>> clearCart() async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.delete(
      Uri.parse('$baseUrl/cart'),
      headers: await _headers(jsonContentType: false),
    );

    if (response.statusCode == 200) {
      return _parseCartItems(jsonDecode(response.body) as Map<String, dynamic>);
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal mengosongkan keranjang'),
    );
  }

  static const String _knownUsersKey = 'known_users_registry';
  static const String _purchaseTransactionsKey = 'purchase_transactions';
  static const String _adminActivityFeedKey = 'admin_activity_feed';

  static String _localLoginHistoryKey(int userId) =>
      'local_login_history_$userId';

  static String _localPurchaseHistoryKey(int userId) =>
      'local_purchase_history_$userId';

  static void _sortHistoriesDescending(List<ActivityHistory> items) {
    items.sort((first, second) {
      final firstDate = DateTime.tryParse(first.createdAt);
      final secondDate = DateTime.tryParse(second.createdAt);
      if (firstDate == null) return secondDate == null ? 0 : 1;
      if (secondDate == null) return -1;
      return secondDate.compareTo(firstDate);
    });
  }

  /// Membaca daftar pengguna yang tercatat pernah daftar, login, atau transaksi di aplikasi.
  static Future<List<TrackedUser>> getTrackedUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_knownUsersKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final users = decoded
          .whereType<Map>()
          .map((e) => TrackedUser.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      users.sort((a, b) {
        final aDate = DateTime.tryParse(
          a.lastSeenAt.isNotEmpty ? a.lastSeenAt : a.createdAt,
        );
        final bDate = DateTime.tryParse(
          b.lastSeenAt.isNotEmpty ? b.lastSeenAt : b.createdAt,
        );
        if (aDate == null) return bDate == null ? 0 : 1;
        if (bDate == null) return -1;
        return bDate.compareTo(aDate);
      });
      return users;
    } catch (_) {
      return [];
    }
  }

  /// Menyimpan atau memperbarui profil pengguna pada daftar pengguna yang terpantau admin.
  static Future<void> upsertTrackedUser(
    User user, {
    bool incrementLogin = false,
    String? loginTimestamp,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final users = await getTrackedUsers();
    final now = (loginTimestamp ?? DateTime.now().toUtc().toIso8601String());

    final index = users.indexWhere(
      (item) =>
          (user.id > 0 && item.id == user.id) ||
          (user.email.isNotEmpty &&
              item.email.toLowerCase() == user.email.toLowerCase()),
    );

    if (index >= 0) {
      final existing = users[index];
      users[index] = TrackedUser(
        id: user.id > 0 ? user.id : existing.id,
        username: user.username.isNotEmpty ? user.username : existing.username,
        fullName: user.fullName.isNotEmpty ? user.fullName : existing.fullName,
        email: user.email.isNotEmpty ? user.email : existing.email,
        phone: user.phone != '-' ? user.phone : existing.phone,
        role: user.role.isNotEmpty ? user.role : existing.role,
        image: user.image.isNotEmpty ? user.image : existing.image,
        isActive: user.isActive,
        lastLoginAt: incrementLogin ? now : existing.lastLoginAt,
        lastSeenAt: now,
        loginCount: incrementLogin
            ? existing.loginCount + 1
            : existing.loginCount,
        createdAt: existing.createdAt.isNotEmpty ? existing.createdAt : now,
      );
    } else {
      users.insert(
        0,
        TrackedUser.fromUser(
          user,
          lastLoginAt: incrementLogin ? now : '',
          lastSeenAt: now,
          loginCount: incrementLogin ? 1 : 0,
          createdAt: now,
        ),
      );
    }

    await prefs.setString(
      _knownUsersKey,
      jsonEncode(users.map((item) => item.toJson()).toList()),
    );
  }

  static Future<List<ActivityHistory>> _readActivityList(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];

    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Format riwayat aktivitas lokal tidak valid');
    }

    return decoded
        .whereType<Map>()
        .map((e) => ActivityHistory.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<void> _appendAdminActivity(ActivityHistory entry) async {
    final prefs = await SharedPreferences.getInstance();
    List<ActivityHistory> existing;
    try {
      existing = await _readActivityList(_adminActivityFeedKey);
    } catch (_) {
      existing = [];
    }
    existing.insert(0, entry);
    if (existing.length > 500) {
      existing = existing.sublist(0, 500);
    }
    await prefs.setString(
      _adminActivityFeedKey,
      jsonEncode(existing.map((item) => item.toJson()).toList()),
    );
  }

  /// Membaca seluruh riwayat aktivitas pengguna (login & pembelian QRIS) untuk admin.
  static Future<List<ActivityHistory>> getAdminActivityFeed() async {
    try {
      final list = await _readActivityList(_adminActivityFeedKey);
      _sortHistoriesDescending(list);
      return list;
    } catch (_) {
      return [];
    }
  }

  /// Membaca riwayat login yang tersimpan di perangkat untuk satu akun.
  static Future<List<ActivityHistory>> getLocalLoginHistories({
    required int userId,
  }) async {
    return _readActivityList(_localLoginHistoryKey(userId));
  }

  /// Membaca riwayat pembelian QRIS yang tersimpan di perangkat untuk satu akun.
  static Future<List<ActivityHistory>> getLocalPurchaseHistories({
    required int userId,
  }) async {
    try {
      return await _readActivityList(_localPurchaseHistoryKey(userId));
    } catch (_) {
      return [];
    }
  }

  /// Mencatat login berhasil secara lokal setelah autentikasi sukses.
  static Future<void> recordSuccessfulLogin({
    required int userId,
    User? user,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await getLocalLoginHistories(userId: userId);
    final now = DateTime.now().toUtc();
    final isoNow = now.toIso8601String();

    User? resolvedUser = user;
    if (resolvedUser == null) {
      final cached = await getCachedUser();
      if (cached != null && cached.id == userId) {
        resolvedUser = cached;
      }
    }

    String resolvedUsername = resolvedUser?.username ?? '';
    String resolvedFullName = resolvedUser?.fullName ?? '';
    String resolvedRole = resolvedUser?.role ?? '';
    if (resolvedUsername.isEmpty) {
      final tracked = await getTrackedUsers();
      for (final item in tracked) {
        if (item.id == userId) {
          resolvedUsername = item.username;
          resolvedFullName = item.fullName;
          resolvedRole = item.role;
          break;
        }
      }
    }

    final entry = ActivityHistory(
      id: -now.microsecondsSinceEpoch,
      activity: 'login',
      description: 'Login berhasil',
      createdAt: isoNow,
      userId: userId,
      username: resolvedUsername,
      userFullName: resolvedFullName,
      userRole: resolvedRole,
    );

    history.insert(0, entry);
    await prefs.setString(
      _localLoginHistoryKey(userId),
      jsonEncode(history.map((item) => item.toJson()).toList()),
    );
    await _appendAdminActivity(entry);
  }

  /// Mengambil daftar seluruh transaksi pembelian QRIS yang tercatat.
  static Future<List<PurchaseTransaction>> getAllPurchaseTransactions({
    int? userId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_purchaseTransactionsKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      var list = decoded
          .whereType<Map>()
          .map(
            (e) => PurchaseTransaction.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
      if (userId != null) {
        list = list.where((tx) => tx.userId == userId).toList();
      }
      list.sort((a, b) {
        final aDate = DateTime.tryParse(a.createdAt);
        final bDate = DateTime.tryParse(b.createdAt);
        if (aDate == null) return bDate == null ? 0 : 1;
        if (bDate == null) return -1;
        return bDate.compareTo(aDate);
      });
      return list;
    } catch (_) {
      return [];
    }
  }

  /// Mengambil detail transaksi pembelian berdasarkan ID transaksi.
  static Future<PurchaseTransaction?> getPurchaseTransactionById(
    String transactionId,
  ) async {
    final all = await getAllPurchaseTransactions();
    for (final tx in all) {
      if (tx.id == transactionId) return tx;
    }
    return null;
  }

  static Future<void> updateLocalPayment(
    String id,
    String action, {
    Map<String, String>? refund,
  }) async {
    if (!await isLoggedIn()) throw Exception('Silakan login');
    final actor = await getCachedUser() ?? await getProfile();
    final prefs = await SharedPreferences.getInstance();
    final rows = await getAllPurchaseTransactions();
    final index = rows.indexWhere((tx) => tx.id == id);
    if (index < 0) throw Exception('Transaksi tidak ditemukan');
    final tx = rows[index];
    final data = tx.toJson();
    final now = DateTime.now().toUtc().toIso8601String();

    if (action == 'refund' &&
        !actor.isAdmin &&
        tx.userId == actor.id &&
        tx.canRequestRefund &&
        refund != null) {
      final reason = (refund['reason'] ?? '').trim();
      final method = (refund['method'] ?? '').trim();
      final number = (refund['number'] ?? '').trim();
      final name = (refund['name'] ?? '').trim();
      final bank = (refund['bank'] ?? '').trim();
      if (reason.length < 10 ||
          !['Rekening bank', 'DANA', 'GoPay'].contains(method) ||
          !RegExp(r'^\d{8,20}$').hasMatch(number) ||
          name.isEmpty ||
          (method == 'Rekening bank' && bank.isEmpty)) {
        throw Exception('Lengkapi data pengembalian dengan benar');
      }
      data['refund'] = {
        'reason': reason,
        'method': method,
        'number': number,
        'name': name,
        if (method == 'Rekening bank') 'bank': bank,
        'requested_at': now,
      };
      data['refund_status'] = 'Refund Diajukan';
    } else if (actor.isAdmin &&
        tx.isPaid &&
        tx.refundStatus == 'Refund Diajukan' &&
        ['Refund Disetujui', 'Refund Ditolak'].contains(action)) {
      data['refund_status'] = action;
      data['refund'] = {...tx.refund, 'reviewed_at': now};
    } else if (actor.isAdmin &&
        tx.isPaid &&
        tx.refundStatus == 'Refund Disetujui' &&
        action == 'Refund Selesai') {
      data['refund_status'] = action;
      data['refund'] = {...tx.refund, 'completed_at': now};
    } else {
      throw Exception('Aksi refund tidak diizinkan untuk status ini');
    }
    rows[index] = PurchaseTransaction.fromJson(data);
    final saved = await prefs.setString(
      _purchaseTransactionsKey,
      jsonEncode(rows.map((e) => e.toJson()).toList()),
    );
    if (!saved) throw Exception('Gagal menyimpan transaksi');
  }

  static String generateQrisReference(DateTime utcNow) {
    final code = (utcNow.microsecondsSinceEpoch % 1000000).toString().padLeft(
      6,
      '0',
    );
    final month = utcNow.month.toString().padLeft(2, '0');
    final day = utcNow.day.toString().padLeft(2, '0');
    return 'QRIS-DROPIT-${utcNow.year}$month$day-$code';
  }

  /// Menyelesaikan pembelian produk dengan metode pembayaran QRIS dan mencatat riwayat aktivitas.
  static Future<PurchaseTransaction> completeQrisPurchase({
    required List<PurchaseItem> items,
    String note = '',
    bool clearCartAfter = false,
    User? buyerOverride,
    String? referenceCode,
  }) async {
    if (items.isEmpty) {
      throw Exception('Tidak ada produk yang dipilih untuk dibayar');
    }

    User? buyer = buyerOverride;
    if (buyer == null) {
      final loggedIn = await isLoggedIn();
      if (!loggedIn) {
        throw Exception('Silakan masuk akun terlebih dahulu untuk membayar');
      }
      buyer = await getCachedUser();
      buyer ??= await getProfile();
    }

    final now = DateTime.now().toUtc();
    final ymd =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final suffix = (now.microsecondsSinceEpoch % 1000000).toString().padLeft(
      6,
      '0',
    );
    final txId = 'TRX-$ymd-$suffix';
    final qrisRef = referenceCode ?? generateQrisReference(now);

    final totalQty = items.fold<int>(0, (sum, item) => sum + item.quantity);
    final totalAmount = items.fold<int>(0, (sum, item) => sum + item.subtotal);

    final tx = PurchaseTransaction(
      id: txId,
      userId: buyer.id,
      username: buyer.username,
      userFullName: buyer.fullName,
      userEmail: buyer.email,
      items: items,
      totalQuantity: totalQty,
      totalAmount: totalAmount,
      paymentMethod: 'QRIS',
      paymentStatus: 'Lunas',
      qrisReference: qrisRef,
      note: note.trim(),
      createdAt: now.toIso8601String(),
    );

    final prefs = await SharedPreferences.getInstance();
    final existingTx = await getAllPurchaseTransactions();
    existingTx.insert(0, tx);
    final saved = await prefs.setString(
      _purchaseTransactionsKey,
      jsonEncode(existingTx.map((item) => item.toJson()).toList()),
    );
    if (!saved) throw Exception('Gagal menyimpan pembayaran');

    await upsertTrackedUser(buyer, incrementLogin: false);

    final activityEntry = ActivityHistory(
      id: -now.microsecondsSinceEpoch,
      activity: 'purchase',
      description:
          'Membeli ${tx.primaryProductSummary} ($totalQty produk) • ${tx.totalAmountText} via QRIS',
      createdAt: tx.createdAt,
      userId: buyer.id,
      username: buyer.username,
      userFullName: buyer.fullName,
      userRole: buyer.role,
      transactionId: tx.id,
      metadata: {
        'transaction_id': tx.id,
        'username': buyer.username,
        'user_full_name': buyer.fullName,
        'total_quantity': totalQty,
        'total_amount': totalAmount,
        'payment_method': 'QRIS',
      },
      receipt: {
        'transaction_id': tx.id,
        'qris_reference': tx.qrisReference,
        'payment_status': tx.paymentStatus,
      },
    );

    final userPurchases = await getLocalPurchaseHistories(userId: buyer.id);
    userPurchases.insert(0, activityEntry);
    await prefs.setString(
      _localPurchaseHistoryKey(buyer.id),
      jsonEncode(userPurchases.map((item) => item.toJson()).toList()),
    );
    await _appendAdminActivity(activityEntry);

    if (clearCartAfter) {
      try {
        await clearCart();
      } catch (_) {
        // Pembayaran tetap tercatat meskipun sinkronisasi hapus keranjang gagal.
      }
    }

    return tx;
  }

  /// Mengambil riwayat aktivitas pengguna melalui GET /histories.
  static Future<List<ActivityHistory>> getHistories() async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final headers = await _headers(jsonContentType: false);
    final List<ActivityHistory> all = [];
    int page = 1;
    int lastPage = 1;

    do {
      final response = await http.get(
        Uri.parse('$baseUrl/histories?page=$page'),
        headers: headers,
      );

      if (response.statusCode == 401) {
        await logout();
        throw Exception('Sesi berakhir, silakan login ulang');
      }

      if (response.statusCode != 200) {
        throw Exception(
          _extractErrorMessage(response, 'Gagal memuat riwayat aktivitas'),
        );
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawList = (decoded['data'] ?? []) as List;
      all.addAll(
        rawList.whereType<Map<String, dynamic>>().map(ActivityHistory.fromJson),
      );
      final pagination = decoded['pagination'];
      if (pagination is Map<String, dynamic>) {
        lastPage = (pagination['last_page'] as num? ?? 1).toInt();
      }
      page++;
    } while (page <= lastPage && page <= 5);

    final userId = await getUserId();
    all.addAll(await getLocalLoginHistories(userId: userId));
    all.addAll(await getLocalPurchaseHistories(userId: userId));
    _sortHistoriesDescending(all);

    return all;
  }
}
