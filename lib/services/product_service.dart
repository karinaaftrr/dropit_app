import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/product.dart';
import 'token_storage.dart';

class ProductService {
  /// GET: Ambil daftar produk (/products) atau cari produk (/products/search?q=...)
  static Future<List<Product>> getProducts({
    String? searchQuery,
    int limit = 30,
    int skip = 0,
  }) async {
    final token = await TokenStorage.getToken();
    final Uri uri;

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = Uri.encodeQueryComponent(searchQuery.trim());
      uri = Uri.parse('${ApiConfig.baseUrl}/products/search?q=$q');
    } else {
      uri = Uri.parse(
        '${ApiConfig.baseUrl}/products?limit=$limit&skip=$skip',
      );
    }

    final response = await http.get(
      uri,
      headers: ApiConfig.headers(bearerToken: token),
    );

    final Map<String, dynamic> data = _tryDecodeJson(response.body);

    if (response.statusCode == 200) {
      final rawList = data['products'];
      if (rawList is List) {
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(Product.fromJson)
            .toList();
      }
      return [];
    }

    final errorMessage =
        data['message']?.toString() ??
        'Gagal memuat daftar produk (HTTP ${response.statusCode}).';
    throw Exception(errorMessage);
  }

  /// GET: Ambil detail satu produk berdasarkan ID (/products/{id})
  static Future<Product> getProductById(int id) async {
    final token = await TokenStorage.getToken();
    final uri = Uri.parse('${ApiConfig.baseUrl}/products/$id');

    final response = await http.get(
      uri,
      headers: ApiConfig.headers(bearerToken: token),
    );

    final Map<String, dynamic> data = _tryDecodeJson(response.body);

    if (response.statusCode == 200) {
      return Product.fromJson(data);
    }

    final errorMessage =
        data['message']?.toString() ??
        'Gagal memuat detail produk #$id (HTTP ${response.statusCode}).';
    throw Exception(errorMessage);
  }

  /// POST: Tambah produk baru ke /products/add dan tangani respons JSON-nya
  static Future<Product> addProduct(Product product) async {
    final token = await TokenStorage.getToken();
    final uri = Uri.parse('${ApiConfig.baseUrl}/products/add');

    final response = await http.post(
      uri,
      headers: ApiConfig.headers(bearerToken: token),
      body: jsonEncode(product.toJson()),
    );

    final Map<String, dynamic> data = _tryDecodeJson(response.body);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return Product.fromJson(data);
    }

    final errorMessage =
        data['message']?.toString() ??
        'Gagal menambahkan produk (HTTP ${response.statusCode}).';
    throw Exception(errorMessage);
  }

  /// PUT: Update produk ke /products/{id} dan tangani respons JSON-nya
  static Future<Product> updateProduct(int id, Product product) async {
    final token = await TokenStorage.getToken();
    final uri = Uri.parse('${ApiConfig.baseUrl}/products/$id');

    final response = await http.put(
      uri,
      headers: ApiConfig.headers(bearerToken: token),
      body: jsonEncode(product.toJson()),
    );

    final Map<String, dynamic> data = _tryDecodeJson(response.body);

    if (response.statusCode == 200) {
      final updated = Product.fromJson(data);
      return updated.copyWith(
        description: product.description,
        category: product.category,
        brand: product.brand,
        stock: product.stock,
        thumbnail: product.thumbnail,
      );
    }

    // Produk baru hasil simulasi POST /products/add (ID > 194) tidak disimpan
    // di database server DummyJSON, sehingga PUT ke ID tersebut mengembalikan 404.
    if (response.statusCode == 404 && id > 194) {
      return product.copyWith(id: id);
    }

    final errorMessage =
        data['message']?.toString() ??
        'Gagal memperbarui produk #$id (HTTP ${response.statusCode}).';
    throw Exception(errorMessage);
  }

  /// DELETE: Hapus produk ke /products/{id} dan tangani respons JSON-nya
  static Future<Product> deleteProduct(int id) async {
    final token = await TokenStorage.getToken();
    final uri = Uri.parse('${ApiConfig.baseUrl}/products/$id');

    final response = await http.delete(
      uri,
      headers: ApiConfig.headers(bearerToken: token),
    );

    final Map<String, dynamic> data = _tryDecodeJson(response.body);

    if (response.statusCode == 200) {
      return Product.fromJson(data);
    }

    // Fallback untuk produk simulasi hasil POST /products/add (ID > 194)
    if (response.statusCode == 404 && id > 194) {
      return Product(
        id: id,
        title: 'Deleted Product',
        description: '',
        price: 0,
        isDeleted: true,
        deletedOn: DateTime.now().toIso8601String(),
      );
    }

    final errorMessage =
        data['message']?.toString() ??
        'Gagal menghapus produk #$id (HTTP ${response.statusCode}).';
    throw Exception(errorMessage);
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
