import 'package:supabase_flutter/supabase_flutter.dart';

final _db = Supabase.instance.client;

class Category {
  Category({required this.id, required this.slug, required this.name});
  final String id;
  final String slug;
  final String name;
}

class Product {
  Product({
    required this.id,
    required this.title,
    required this.price,
    required this.currency,
    this.promoPrice,
    this.coverUrl,
    this.sales = 0,
    this.rating,
  });

  final String id;
  final String title;
  final num price;
  final num? promoPrice;
  final String currency;
  final String? coverUrl;
  final int sales;
  final num? rating;

  num get finalPrice => promoPrice ?? price;
  bool get isFree => finalPrice == 0;

  factory Product.fromRow(Map<String, dynamic> r) {
    final cover = r['cover_path'] as String?;
    return Product(
      id: r['id'] as String,
      title: r['title'] as String,
      price: r['price'] as num,
      promoPrice: r['promo_price'] as num?,
      currency: r['currency'] as String,
      coverUrl:
          cover == null ? null : _db.storage.from('previews').getPublicUrl(cover),
      sales: (r['sales_count'] as num?)?.toInt() ?? 0,
      rating: r['avg_rating'] as num?,
    );
  }
}

/// Toutes les données viennent de la vraie base Supabase.
class Repo {
  static Future<List<Category>> categories() async {
    final rows = await _db
        .from('categories')
        .select('id,slug,name_fr')
        .eq('is_active', true)
        .order('sort_order', ascending: true);
    return rows
        .map<Category>((r) => Category(
              id: r['id'] as String,
              slug: r['slug'] as String,
              name: r['name_fr'] as String,
            ))
        .toList();
  }

  static Future<List<Product>> products({
    String order = 'created_at',
    bool free = false,
    int limit = 10,
  }) async {
    var q = _db
        .from('products')
        .select('id,title,price,promo_price,currency,cover_path,sales_count,avg_rating')
        .eq('status', 'approved');
    if (free) q = q.eq('price', 0);
    final rows = await q.order(order, ascending: false).limit(limit);
    return rows.map<Product>((r) => Product.fromRow(r)).toList();
  }
}
