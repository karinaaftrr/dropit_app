class Product {
  final int id;
  final int? categoryId;
  final String title;
  final String slug;
  final String sku;
  final String description;
  final double price;
  final double? weight;
  final double rating;
  final int stock;
  final String brand;
  final String category;
  final String thumbnail;
  final bool isActive;

  Product({
    required this.id,
    this.categoryId,
    required this.title,
    this.slug = '',
    this.sku = '-',
    required this.description,
    required this.price,
    this.weight,
    this.rating = 4.8,
    this.stock = 0,
    this.brand = '-',
    this.category = 'general',
    this.thumbnail = '',
    this.isActive = true,
  });

  int get hargaRupiah {
    if (price <= 0) return 0;
    return price.round();
  }

  String get hargaText {
    final angka = hargaRupiah.toString();
    String hasil = '';
    for (int i = 0; i < angka.length; i++) {
      if (i > 0 && (angka.length - i) % 3 == 0) {
        hasil += '.';
      }
      hasil += angka[i];
    }
    return 'Rp$hasil';
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse((value ?? '').toString()) ?? 0;
  }

  static double? _parseNullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int _parseInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse((value ?? '').toString()) ?? 0;
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final normalized = value?.toString().toLowerCase();
    return normalized == 'true' || normalized == '1';
  }

  static String _resolveThumbnail(Map<String, dynamic> json) {
    final raw = (json['image_url'] ?? json['image'] ?? json['thumbnail'] ?? '')
        .toString()
        .trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    return 'https://mola.forloop.my.id/storage/$raw';
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawCategory = json['category'];
    final categoryName = rawCategory is Map
        ? (rawCategory['name'] ?? 'general').toString()
        : (rawCategory ?? 'general').toString();
    final categoryId = rawCategory is Map
        ? _parseNullableInt(rawCategory['id'])
        : _parseNullableInt(json['category_id']);
    final skuValue = (json['sku'] ?? json['brand'] ?? '-').toString();

    return Product(
      id: _parseInt(json['id']),
      categoryId: categoryId,
      title: (json['name'] ?? json['title'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      sku: skuValue,
      description: (json['description'] ?? '').toString(),
      price: _parseDouble(json['price']),
      weight: _parseNullableDouble(json['weight']),
      rating: json['rating'] != null ? _parseDouble(json['rating']) : 4.8,
      stock: _parseInt(json['stock']),
      brand: skuValue,
      category: categoryName,
      thumbnail: _resolveThumbnail(json),
      isActive: json.containsKey('is_active')
          ? _parseBool(json['is_active'])
          : true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (categoryId != null) 'category_id': categoryId,
      'name': title,
      'title': title,
      if (slug.isNotEmpty) 'slug': slug,
      'sku': sku,
      'description': description,
      'price': price,
      if (weight != null) 'weight': weight,
      'stock': stock,
      'brand': brand,
      'category': category,
      if (thumbnail.isNotEmpty) 'image_url': thumbnail,
      'is_active': isActive,
    };
  }
}
