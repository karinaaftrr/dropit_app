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
      if (token != null) 'Authorization': 'Bearer $token',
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

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('user_id');
    orders.clear();
    _ordersLoaded = false;
  }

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

    final data = jsonDecode(response.body);
    final prefs = await SharedPreferences.getInstance();

    if (response.statusCode == 200) {
      final user = User.fromJson(data);
      await prefs.setString('access_token', data['accessToken'] ?? '');
      await prefs.setInt('user_id', user.id);
      return user;
    }

    final savedUser = prefs.getString('local_user');
    final savedPass = prefs.getString('local_password');
    if (savedUser != null && savedPass == password) {
      final userMap = jsonDecode(savedUser);
      if (userMap['username'] == username) {
        final user = User.fromJson(userMap);
        await prefs.setString('access_token', 'local_token');
        await prefs.setInt('user_id', user.id);
        return user;
      }
    }

    throw Exception(data['message'] ?? 'Login gagal');
  }

  static Future<void> register(
    String fullName,
    String username,
    String password,
  ) async {
    final parts = fullName.split(' ');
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

  static Future<User> getProfile() async {
    final token = await getToken();
    if (token == null) throw Exception('Belum login');

    final prefs = await SharedPreferences.getInstance();

    if (token == 'local_token') {
      final savedUser = prefs.getString('local_user');
      if (savedUser != null) {
        final user = User.fromJson(jsonDecode(savedUser));
        await prefs.setInt('user_id', user.id);
        return user;
      }
    }

    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: await _headers(),
    );

    if (response.statusCode == 200) {
      final user = User.fromJson(jsonDecode(response.body));
      await prefs.setInt('user_id', user.id);
      return user;
    }

    await logout();
    throw Exception('Sesi berakhir, silakan login ulang');
  }

  static Future<List<Product>> getProducts({String search = ''}) async {
    final url = search.isNotEmpty
        ? '$baseUrl/products/search?q=$search'
        : '$baseUrl/products?limit=30';

    final response = await http.get(
      Uri.parse(url),
      headers: await _headers(),
    );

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
