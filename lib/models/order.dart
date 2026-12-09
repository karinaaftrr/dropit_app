class Order {
  final int id;
  final int productId;
  final String title;
  final double price;
  final int quantity;
  final String thumbnail;

  Order({
    required this.id,
    required this.productId,
    required this.title,
    required this.price,
    required this.quantity,
    this.thumbnail = '',
  });

  int get hargaSatuan {
    if (price <= 0) return 0;
    return price.round();
  }

  int get totalHarga => hargaSatuan * quantity;

  String get hargaText => formatRupiah(hargaSatuan);

  String get totalText => formatRupiah(totalHarga);

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse((value ?? '').toString()) ?? 0;
  }

  static int _parseInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse((value ?? '').toString()) ?? 0;
  }

  static String _resolveThumbnail(Map<String, dynamic>? product) {
    if (product == null) return '';
    final raw =
        (product['image_url'] ?? product['image'] ?? product['thumbnail'] ?? '')
            .toString()
            .trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    return 'https://mola.forloop.my.id/storage/$raw';
  }

  factory Order.fromMolaCartItem(Map<String, dynamic> json) {
    final product = json['product'] is Map<String, dynamic>
        ? json['product'] as Map<String, dynamic>
        : null;

    return Order(
      id: _parseInt(json['id']),
      productId: _parseInt(product?['id'] ?? json['product_id']),
      title: (product?['name'] ?? json['title'] ?? '').toString(),
      price: _parseDouble(json['price']),
      quantity: _parseInt(json['quantity'] ?? 1),
      thumbnail: _resolveThumbnail(product),
    );
  }

  static String formatRupiah(int amount) {
    final angka = amount.toString();
    String hasil = '';
    for (int i = 0; i < angka.length; i++) {
      if (i > 0 && (angka.length - i) % 3 == 0) {
        hasil += '.';
      }
      hasil += angka[i];
    }
    return 'Rp$hasil';
  }
}
