import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../models/user.dart';

class ApiService {
  static const String baseUrl = 'https://dummyjson.com';
  static const String apiKey = 'moL@-2026';

  static List<Order> orders = [];
  static bool _ordersLoaded = false;
  static int _localOrderId = 100;

  static Future<Map<String, String>> _headers() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      'x-api-key': apiKey,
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

  static String _overrideKey(int userId) => 'profile_override_$userId';
  static String _removedProfileImageKey(int userId) =>
      'profile_image_removed_$userId';

  static User _applyOverride(SharedPreferences prefs, User baseUser) {
    final raw = prefs.getString(_overrideKey(baseUser.id));
    if (raw == null || raw.isEmpty) return baseUser;
    try {
      final overrideMap = jsonDecode(raw) as Map<String, dynamic>;
      final overrideUser = User.fromJson(overrideMap);
      return baseUser.copyWith(
        firstName: overrideUser.firstName.isNotEmpty
            ? overrideUser.firstName
            : baseUser.firstName,
        lastName: overrideUser.lastName,
        username: overrideUser.username.isNotEmpty
            ? overrideUser.username
            : baseUser.username,
        email: overrideUser.email.isNotEmpty
            ? overrideUser.email
            : baseUser.email,
        phone: overrideUser.phone,
        gender: overrideUser.gender,
        birthDate: overrideUser.birthDate,
        address: overrideUser.address,
        image: prefs.getBool(_removedProfileImageKey(baseUser.id)) == true
            ? ''
            : overrideUser.image.isNotEmpty
            ? overrideUser.image
            : baseUser.image,
      );
    } catch (_) {
      return baseUser;
    }
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('user_id');
    await prefs.remove('session_password');
    orders.clear();
    _ordersLoaded = false;
  }

  /// Autentikasi pengguna melalui POST /auth/login (dengan fallback akun lokal hasil register/edit).
  static Future<User> login(String username, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: await _headers(),
      body: jsonEncode({
        'username': username,
        'password': password,
        'expiresInMins': 60,
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final prefs = await SharedPreferences.getInstance();

    if (response.statusCode == 200) {
      final baseUser = User.fromJson(data);
      final user = _applyOverride(prefs, baseUser);
      await prefs.setString(
        'access_token',
        (data['accessToken'] ?? '').toString(),
      );
      await prefs.setInt('user_id', user.id);
      await prefs.setString('session_password', password);
      return user;
    }

    final savedUser = prefs.getString('local_user');
    final savedPass = prefs.getString('local_password');
    if (savedUser != null && savedPass == password) {
      final userMap = jsonDecode(savedUser) as Map<String, dynamic>;
      if (userMap['username'] == username) {
        final user = _applyOverride(prefs, User.fromJson(userMap));
        await prefs.setString('access_token', 'local_token');
        await prefs.setInt('user_id', user.id);
        await prefs.setString('session_password', password);
        return user;
      }
    }

    throw Exception(data['message'] ?? 'Login gagal');
  }

  /// Registrasi pengguna baru melalui POST /users/add dan menyimpan kredensial lokal.
  static Future<void> register(
    String fullName,
    String username,
    String password,
  ) async {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    final firstName = parts.first;
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    final response = await http.post(
      Uri.parse('$baseUrl/users/add'),
      headers: await _headers(),
      body: jsonEncode({
        'firstName': firstName,
        'lastName': lastName,
        'username': username,
        'email': '$username@dropit.id',
        'password': password,
        'phone': '-',
        'image': 'https://dummyjson.com/icon/$username/128',
      }),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Registrasi gagal');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_user', response.body);
    await prefs.setString('local_password', password);
  }

  /// Mengambil data profil pengguna aktif melalui GET /auth/me (atau cache lokal).
  static Future<User> getProfile() async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final prefs = await SharedPreferences.getInstance();

    if (token == 'local_token') {
      final savedUser = prefs.getString('local_user');
      if (savedUser != null) {
        final user = _applyOverride(
          prefs,
          User.fromJson(jsonDecode(savedUser) as Map<String, dynamic>),
        );
        await prefs.setInt('user_id', user.id);
        return user;
      }
      throw Exception('Data profil lokal tidak ditemukan');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: await _headers(),
    );

    if (response.statusCode == 200) {
      final baseUser = User.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
      final user = _applyOverride(prefs, baseUser);
      await prefs.setInt('user_id', user.id);
      return user;
    }

    await logout();
    throw Exception('Sesi berakhir, silakan login ulang');
  }

  static String _extractErrorMessage(http.Response response, String fallback) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}
    return fallback;
  }

  static Future<User> updateProfileImage({
    required User currentUser,
    required String imageDataUrl,
  }) async {
    final updated = currentUser.copyWith(image: imageDataUrl);
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(updated.toJson());
    await prefs.remove(_removedProfileImageKey(updated.id));
    await prefs.setString(_overrideKey(updated.id), encoded);
    await prefs.setString('local_user', encoded);
    return updated;
  }

  static Future<User> removeProfileImage({required User currentUser}) async {
    final updated = currentUser.copyWith(image: '');
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(updated.toJson());
    await prefs.setBool(_removedProfileImageKey(updated.id), true);
    await prefs.setString(_overrideKey(updated.id), encoded);
    await prefs.setString('local_user', encoded);
    return updated;
  }

  /// Memperbarui data profil pengguna melalui PUT /users/{id} dan menyinkronkan cache lokal.
  static Future<User> updateProfile({
    required User currentUser,
    required String firstName,
    required String lastName,
    required String username,
    required String email,
    required String phone,
    required String gender,
    required String birthDate,
    required String address,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    final payload = {
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'username': username.trim(),
      'email': email.trim(),
      'phone': phone.trim().isEmpty ? '-' : phone.trim(),
      'gender': gender.trim().isEmpty ? '-' : gender.trim(),
      'birthDate': birthDate.trim().isEmpty ? '-' : birthDate.trim(),
      'address': {'address': address.trim().isEmpty ? '-' : address.trim()},
    };

    final response = await http.put(
      Uri.parse('$baseUrl/users/${currentUser.id}'),
      headers: await _headers(),
      body: jsonEncode(payload),
    );

    final isLocalFallback =
        token == 'local_token' && response.statusCode == 404;

    if (response.statusCode == 200 || isLocalFallback) {
      User updated;
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final apiUser = User.fromJson(data);
        updated = currentUser.copyWith(
          firstName: apiUser.firstName.isNotEmpty
              ? apiUser.firstName
              : firstName.trim(),
          lastName: lastName.trim(),
          username: apiUser.username.isNotEmpty
              ? apiUser.username
              : username.trim(),
          email: apiUser.email.isNotEmpty ? apiUser.email : email.trim(),
          phone: phone.trim().isEmpty ? '-' : phone.trim(),
          gender: gender.trim().isEmpty ? '-' : gender.trim(),
          birthDate: birthDate.trim().isEmpty ? '-' : birthDate.trim(),
          address: address.trim().isEmpty ? '-' : address.trim(),
        );
      } else {
        updated = currentUser.copyWith(
          firstName: firstName.trim(),
          lastName: lastName.trim(),
          username: username.trim(),
          email: email.trim(),
          phone: phone.trim().isEmpty ? '-' : phone.trim(),
          gender: gender.trim().isEmpty ? '-' : gender.trim(),
          birthDate: birthDate.trim().isEmpty ? '-' : birthDate.trim(),
          address: address.trim().isEmpty ? '-' : address.trim(),
        );
      }

      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(updated.toJson());
      await prefs.setString(_overrideKey(updated.id), encoded);
      await prefs.setString('local_user', encoded);

      final sessionPass = prefs.getString('session_password');
      if (sessionPass != null && prefs.getString('local_password') == null) {
        await prefs.setString('local_password', sessionPass);
      }

      return updated;
    }

    throw Exception(_extractErrorMessage(response, 'Gagal memperbarui profil'));
  }

  /// Mengubah kata sandi pengguna melalui PUT /users/{id} dan memperbarui kredensial sesi lokal.
  static Future<void> changePassword({
    required User currentUser,
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) throw Exception('Belum login');

    if (newPassword.length < 4) {
      throw Exception('Kata sandi baru minimal 4 karakter');
    }

    final prefs = await SharedPreferences.getInstance();
    final savedSessionPass = prefs.getString('session_password');
    final savedLocalPass = prefs.getString('local_password');
    final expectedPass = savedSessionPass ?? savedLocalPass;

    if (expectedPass != null && expectedPass != currentPassword) {
      throw Exception('Kata sandi saat ini tidak sesuai');
    }

    final response = await http.put(
      Uri.parse('$baseUrl/users/${currentUser.id}'),
      headers: await _headers(),
      body: jsonEncode({'password': newPassword}),
    );

    final isLocalFallback =
        token == 'local_token' && response.statusCode == 404;

    if (response.statusCode == 200 || isLocalFallback) {
      await prefs.setString('session_password', newPassword);
      await prefs.setString('local_password', newPassword);
      await prefs.setString('local_user', jsonEncode(currentUser.toJson()));
      return;
    }

    throw Exception(
      _extractErrorMessage(response, 'Gagal mengubah kata sandi'),
    );
  }

  static Future<List<Product>> getProducts({String search = ''}) async {
    final url = search.isNotEmpty
        ? '$baseUrl/products/search?q=$search'
        : '$baseUrl/products?limit=30';

    final response = await http.get(Uri.parse(url), headers: await _headers());

    if (response.statusCode != 200) {
      throw Exception('Gagal memuat produk');
    }

    final data = jsonDecode(response.body);
    List<Product> products = [];
    for (var item in data['products']) {
      products.add(Product.fromJson(item));
    }
    return products;
  }

  static Future<Product> getProductDetail(int id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/products/$id'),
      headers: await _headers(),
    );

    if (response.statusCode == 200) {
      return Product.fromJson(jsonDecode(response.body));
    }

    throw Exception('Gagal memuat detail produk');
  }

  static Future<List<Order>> getOrders({bool refresh = false}) async {
    if (_ordersLoaded && !refresh) return orders;

    final userId = await getUserId();
    final response = await http.get(
      Uri.parse('$baseUrl/carts/user/$userId'),
      headers: await _headers(),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      List<Order> fetched = [];
      for (var cart in data['carts']) {
        final cartId = (cart['id'] as num? ?? 0).toInt();
        final items = cart['products'] as List? ?? [];
        if (items.isNotEmpty) {
          final first = items.first;
          fetched.add(
            Order(
              id: cartId,
              productId: (first['id'] as num? ?? 0).toInt(),
              title: (first['title'] ?? '').toString(),
              price: (first['price'] as num? ?? 0).toDouble(),
              quantity: (first['quantity'] as num? ?? 1).toInt(),
              thumbnail: (first['thumbnail'] ?? '').toString(),
            ),
          );
        }
      }

      if (!_ordersLoaded) {
        orders = [...orders, ...fetched];
        _ordersLoaded = true;
      }
      return orders;
    }

    return orders;
  }

  static Future<Order> buyProduct(Product product, int quantity) async {
    final userId = await getUserId();
    final response = await http.post(
      Uri.parse('$baseUrl/carts/add'),
      headers: await _headers(),
      body: jsonEncode({
        'userId': userId,
        'products': [
          {'id': product.id, 'quantity': quantity},
        ],
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = jsonDecode(response.body);
      final items = data['products'] as List? ?? [];
      final item = items.isNotEmpty ? items.first : null;

      _localOrderId++;
      final order = Order(
        id: _localOrderId,
        productId: product.id,
        title: (item?['title'] ?? product.title).toString(),
        price: (item?['price'] as num? ?? product.price).toDouble(),
        quantity: (item?['quantity'] as num? ?? quantity).toInt(),
        thumbnail: (item?['thumbnail'] ?? product.thumbnail).toString(),
      );

      orders.insert(0, order);
      return order;
    }

    throw Exception('Gagal membeli produk');
  }

  static Future<Order> updateOrderQuantity(Order order, int newQuantity) async {
    final response = await http.put(
      Uri.parse('$baseUrl/carts/${order.id}'),
      headers: await _headers(),
      body: jsonEncode({
        'merge': false,
        'products': [
          {'id': order.productId, 'quantity': newQuantity},
        ],
      }),
    );

    if (response.statusCode == 200 || order.id > 50) {
      if (response.statusCode == 200) {
        jsonDecode(response.body);
      }

      final updated = Order(
        id: order.id,
        productId: order.productId,
        title: order.title,
        price: order.price,
        quantity: newQuantity,
        thumbnail: order.thumbnail,
      );

      final index = orders.indexWhere((o) => o.id == order.id);
      if (index != -1) orders[index] = updated;
      return updated;
    }

    throw Exception('Gagal mengubah jumlah pembelian');
  }

  static Future<bool> deleteOrder(int orderId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/carts/$orderId'),
      headers: await _headers(),
    );

    if (response.statusCode == 200 || orderId > 50) {
      if (response.statusCode == 200) {
        jsonDecode(response.body);
      }
      orders.removeWhere((o) => o.id == orderId);
      return true;
    }

    throw Exception('Gagal membatalkan pembelian');
  }
}
