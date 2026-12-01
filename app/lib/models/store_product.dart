class StoreProduct {
  const StoreProduct({
    required this.slug,
    required this.name,
    required this.summary,
    required this.category,
    required this.categoryName,
    required this.price,
    required this.image,
    required this.brand,
    required this.rating,
    required this.ratingCount,
    required this.featured,
    required this.inStock,
    required this.tags,
  });

  final String slug;
  final String name;
  final String summary;
  final String category;
  final String categoryName;
  final double price;
  final String? image;
  final String? brand;
  final double rating;
  final int ratingCount;
  final bool featured;
  final bool inStock;
  final List<String> tags;

  factory StoreProduct.fromJson(Map<String, dynamic> json) {
    final price = json['price'];
    final image = json['image'];
    return StoreProduct(
      slug: '${json['slug'] ?? json['id'] ?? ''}',
      name: '${json['name'] ?? 'Untitled product'}',
      summary: '${json['summary'] ?? json['subtitle'] ?? ''}',
      category: '${json['category'] ?? ''}',
      categoryName: '${json['category_name'] ?? json['category'] ?? ''}',
      price: _number(price is Map ? price['amount'] : price),
      image: image is Map ? image['url']?.toString() : image?.toString(),
      brand: json['brand']?.toString(),
      rating: _number(json['rating_average']),
      ratingCount: _number(json['rating_count']).round(),
      featured: json['is_featured'] == true,
      inStock: json['in_stock'] != false,
      tags: (json['tags'] as List? ?? const []).map((tag) => '$tag').toList(),
    );
  }

  static double _number(dynamic value) => double.tryParse('$value') ?? 0;
}
