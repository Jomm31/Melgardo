// lib/models/product.dart

/// Store categories. A product can be in one or more of them.
class ProductCategory {
  ProductCategory._();
  static const necktie = 'Necktie';
  static const accessories = 'Accessories';
  static const tops = 'Tops';
  static const bags = 'Bags';

  static const all = [necktie, accessories, tops, bags];

  /// Maps older category names (e.g. "Scarves") onto the current ones.
  static String normalize(String value) {
    final v = value.trim().toLowerCase();
    if (v.startsWith('necktie') || v == 'ties' || v == 'tie') return necktie;
    if (v.startsWith('bag')) return bags;
    if (v.startsWith('top')) return tops;
    return accessories; // accessories, scarves, anything else
  }
}

class Product {
  final String id;
  final String name;

  /// Main category (the first of [categories]), kept for older code + data.
  final String category;

  /// Categories as stored; may be empty on older data (then [category]).
  final List<String> _categories;

  /// Every category this product appears under.
  List<String> get categories => _categories.isEmpty ? [category] : _categories;
  final double price;
  final double rating;
  final int reviewCount;
  final String description;
  final String imageUrl;
  final List<String> images;
  final int stock;

  const Product({
    required this.id,
    required this.name,
    required this.category,
    this._categories = const [],
    required this.price,
    required this.rating,
    required this.reviewCount,
    required this.description,
    required this.imageUrl,
    this.images = const [],
    required this.stock,
  });

  bool inCategory(String c) => categories.contains(c);

  /// "Necktie · Accessories"
  String get categoryLabel => categories.join(' · ');

  /// All images for this product. Defaults to [imageUrl] if [images] is empty.
  List<String> get allImages => images.isNotEmpty ? images : [imageUrl];

  /// Indicates if this item is a multi-image pack (Shopee-style swiping).
  bool get isPack => allImages.length > 1;

  bool get isLowStock => stock <= 5;

  /// No units left. Customers see a "Sold out" label and the item sorts last.
  bool get isSoldOut => stock <= 0;

  Product copyWith({
    String? id,
    String? name,
    String? category,
    List<String>? categories,
    double? price,
    double? rating,
    int? reviewCount,
    String? description,
    String? imageUrl,
    List<String>? images,
    int? stock,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      category: categories?.first ?? category ?? this.category,
      categories:
          categories ?? (category != null ? [category] : this.categories),
      price: price ?? this.price,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      images: images ?? this.images,
      stock: stock ?? this.stock,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'category': category,
    'categories': categories,
    'price': price,
    'rating': rating,
    'reviewCount': reviewCount,
    'description': description,
    'imageUrl': imageUrl,
    'images': images,
    'stock': stock,
  };

  factory Product.fromMap(String id, Map<String, dynamic> map) {
    final cats = <String>{
      for (final c in (map['categories'] as List?) ?? const [])
        ProductCategory.normalize(c.toString()),
    }.toList();
    final main = ProductCategory.normalize(
      (map['category'] ?? ProductCategory.accessories) as String,
    );
    return Product(
      id: id,
      name: (map['name'] ?? '') as String,
      category: cats.isNotEmpty ? cats.first : main,
      categories: cats.isNotEmpty ? cats : [main],
      price: (map['price'] as num?)?.toDouble() ?? 0,
      rating: (map['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (map['reviewCount'] as num?)?.toInt() ?? 0,
      description: (map['description'] ?? '') as String,
      imageUrl: (map['imageUrl'] ?? '') as String,
      images: ((map['images'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      stock: (map['stock'] as num?)?.toInt() ?? 0,
    );
  }
}
