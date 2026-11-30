class Product {
  final int id;
  final String title;
  final String description;
  final double price;
  final double discountPercentage;
  final double rating;
  final int stock;
  final String brand;
  final String category;
  final String thumbnail;
  final List<String> images;
  final bool isDeleted;
  final String? deletedOn;

  const Product({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    this.discountPercentage = 0.0,
    this.rating = 0.0,
    this.stock = 0,
    this.brand = '-',
    this.category = 'general',
    this.thumbnail = '',
    this.images = const [],
    this.isDeleted = false,
    this.deletedOn,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawImages = json['images'];
    final parsedImages = <String>[];
    if (rawImages is List) {
      for (final item in rawImages) {
        if (item != null && item.toString().isNotEmpty) {
          parsedImages.add(item.toString());
        }
      }
    }

    final thumb = (json['thumbnail'] ?? '').toString();

    return Product(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? 'Tanpa Nama').toString(),
      description: (json['description'] ?? '').toString(),
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      discountPercentage:
          (json['discountPercentage'] as num?)?.toDouble() ?? 0.0,
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      brand: (json['brand'] ?? '-').toString(),
      category: (json['category'] ?? 'general').toString(),
      thumbnail: thumb.isNotEmpty
          ? thumb
          : (parsedImages.isNotEmpty ? parsedImages.first : ''),
      images: parsedImages,
      isDeleted: json['isDeleted'] == true,
      deletedOn: json['deletedOn']?.toString(),
    );
  }

  /// Konversi ke Map untuk dikirim sebagai JSON body pada POST / PUT
  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'price': price,
      'discountPercentage': discountPercentage,
      'rating': rating,
      'stock': stock,
      'brand': brand,
      'category': category,
      if (thumbnail.isNotEmpty) 'thumbnail': thumbnail,
      if (images.isNotEmpty) 'images': images,
    };
  }

  Product copyWith({
    int? id,
    String? title,
    String? description,
    double? price,
    double? discountPercentage,
    double? rating,
    int? stock,
    String? brand,
    String? category,
    String? thumbnail,
    List<String>? images,
    bool? isDeleted,
    String? deletedOn,
  }) {
    return Product(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      discountPercentage: discountPercentage ?? this.discountPercentage,
      rating: rating ?? this.rating,
      stock: stock ?? this.stock,
      brand: brand ?? this.brand,
      category: category ?? this.category,
      thumbnail: thumbnail ?? this.thumbnail,
      images: images ?? this.images,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedOn: deletedOn ?? this.deletedOn,
    );
  }
}
