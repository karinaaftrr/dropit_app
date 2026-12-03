class Product {
  final int id;
  final String title;
  final String description;
  final double price;
  final double rating;
  final int stock;
  final String brand;
  final String category;
  final String thumbnail;

  Product({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    this.rating = 4.8,
    this.stock = 0,
    this.brand = '-',
    this.category = 'general',
    this.thumbnail = '',
  });

  int get hargaRupiah {
    if (price <= 0) return 0;
    if (price < 5000) return (price * 15000).round();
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

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: (json['id'] as num? ?? 0).toInt(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      price: (json['price'] as num? ?? 0).toDouble(),
      rating: (json['rating'] as num? ?? 0).toDouble(),
      stock: (json['stock'] as num? ?? 0).toInt(),
      brand: (json['brand'] ?? '-').toString(),
      category: (json['category'] ?? 'general').toString(),
      thumbnail: (json['thumbnail'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'price': price,
      'stock': stock,
      'brand': brand,
      'category': category,
    };
  }
}
