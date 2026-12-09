class Category {
  final int id;
  final String name;
  final String slug;
  final String description;
  final String imageUrl;
  final bool isActive;
  final int? productsCount;

  Category({
    required this.id,
    required this.name,
    this.slug = '',
    this.description = '',
    this.imageUrl = '',
    this.isActive = true,
    this.productsCount,
  });

  static String _resolveImageUrl(Map<String, dynamic> json) {
    final raw = (json['image_url'] ?? json['image'] ?? '').toString().trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    return 'https://mola.forloop.my.id/storage/$raw';
  }

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: (json['id'] as num? ?? 0).toInt(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      imageUrl: _resolveImageUrl(json),
      isActive: json['is_active'] as bool? ?? true,
      productsCount: (json['products_count'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'description': description,
      'image_url': imageUrl,
      'is_active': isActive,
      if (productsCount != null) 'products_count': productsCount,
    };
  }
}
