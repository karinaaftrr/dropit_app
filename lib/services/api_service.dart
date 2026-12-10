import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/activity_history.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/user.dart';

class ApiService {
  static const String baseUrl = 'https://mola.forloop.my.id/api';
  static const String apiKey = 'moL@-2026';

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
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
      }),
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
      await _saveUserSession(
        prefs,
        user,
        token: token,
        password: password,
      );
      await recordSuccessfulLogin(userId: user.id);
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
      return updated;
    }

    throw Exception(_extractErrorMessage(response, 'Gagal mengunggah foto profil'));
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
      return updated;
    }

    throw Exception(_extractErrorMessage(response, 'Gagal menghapus foto profil'));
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
      'phone': trimmedPhone.isEmpty || trimmedPhone == '-' ? null : trimmedPhone,
      'gender': (trimmedGender == 'male' || trimmedGender == 'female')
          ? trimmedGender
          : null,
      'birth_date': trimmedBirthDate.isEmpty || trimmedBirthDate == '-'
          ? null
          : trimmedBirthDate,
      'address':
          trimmedAddress.isEmpty || trimmedAddress == '-' ? null : trimmedAddress,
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
    Future<http.Response> sendWith(String httpMethod, {bool spoofPut = false}) async {
      final request = http.MultipartRequest(httpMethod, uri);
      request.headers.addAll(
        await _headers(jsonContentType: false),
      );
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

  /// Mengambil daftar seluruh kategori aktif dari GET /categories.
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
        throw Exception(_extractErrorMessage(response, 'Gagal memuat kategori'));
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
      return Category.fromJson(data);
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
      return Category.fromJson(data);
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
      return Category.fromJson(data);
    }

    throw Exception(_extractErrorMessage(response, 'Gagal memperbarui kategori'));
  }

  /// Menghapus kategori melalui DELETE /categories/{id} (khusus admin).
  static Future<void> deleteCategory(int id) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final response = await http.delete(
      Uri.parse('$baseUrl/categories/$id'),
      headers: await _headers(jsonContentType: false),
    );

    if (response.statusCode == 200) return;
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
      return Product.fromJson(data);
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
      return Product.fromJson(data);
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
      return Product.fromJson(data);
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

    if (response.statusCode == 200) return;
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
      body: jsonEncode({
        'product_id': product.id,
        'quantity': quantity,
      }),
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

  static String _localLoginHistoryKey(int userId) =>
      'local_login_history_$userId';

  /// Membaca riwayat login yang tersimpan di perangkat untuk satu akun.
  static Future<List<ActivityHistory>> getLocalLoginHistories({
    required int userId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localLoginHistoryKey(userId));
    if (raw == null || raw.isEmpty) return [];

    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Format riwayat login lokal tidak valid');
    }

    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ActivityHistory.fromJson)
        .toList();
  }

  /// Mencatat login berhasil secara lokal setelah autentikasi sukses.
  static Future<void> recordSuccessfulLogin({required int userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await getLocalLoginHistories(userId: userId);
    final now = DateTime.now().toUtc();
    history.insert(
      0,
      ActivityHistory(
        id: -now.microsecondsSinceEpoch,
        activity: 'login',
        description: 'Login berhasil',
        createdAt: now.toIso8601String(),
      ),
    );
    await prefs.setString(
      _localLoginHistoryKey(userId),
      jsonEncode(history.map((item) => item.toJson()).toList()),
    );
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
    all.sort((first, second) {
      final firstDate = DateTime.tryParse(first.createdAt);
      final secondDate = DateTime.tryParse(second.createdAt);
      if (firstDate == null) return secondDate == null ? 0 : 1;
      if (secondDate == null) return -1;
      return secondDate.compareTo(firstDate);
    });

    return all;
  }
}
