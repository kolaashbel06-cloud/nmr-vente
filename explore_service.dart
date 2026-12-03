import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'repository.dart';
import 'seller_service.dart';

final _c = Supabase.instance.client;

/// Permet à l'accueil d'ouvrir Explorer sur une catégorie précise.
final ValueNotifier<String?> exploreCategory = ValueNotifier(null);

/// Permet à l'accueil de placer le curseur dans la recherche d'Explorer.
final ValueNotifier<int> exploreFocusTick = ValueNotifier(0);

class ExploreFilters {
  String? categoryId;
  String? categoryName;
  int? minPrice;
  int? maxPrice;
  String priceType = 'all'; // all, free, paid
  String? format;
  String sort = 'relevance';

  ExploreFilters copy() => ExploreFilters()
    ..categoryId = categoryId
    ..categoryName = categoryName
    ..minPrice = minPrice
    ..maxPrice = maxPrice
    ..priceType = priceType
    ..format = format
    ..sort = sort;

  bool get active =>
      categoryId != null ||
      minPrice != null ||
      maxPrice != null ||
      priceType != 'all' ||
      format != null;
}

class ExploreService {
  static const pageSize = 20;

  static const sortLabels = {
    'relevance': 'Pertinence',
    'recent': 'Plus récents',
    'sales': 'Plus vendus',
    'price_asc': 'Prix croissant',
    'price_desc': 'Prix décroissant',
    'rating': 'Mieux notés',
  };

  static String _clean(String q) => q.replaceAll(RegExp(r'[,()%*\\"{}]'), ' ').trim();

  static Future<List<Product>> search(String query, ExploreFilters f, int page) async {
    var q = _c
        .from('products')
        .select('id,title,price,promo_price,currency,cover_path,sales_count,avg_rating')
        .eq('status', 'approved');

    final text = _clean(query);
    if (text.length >= 2) {
      final conds = <String>['title.ilike.*$text*', 'description.ilike.*$text*'];
      if (!text.contains(' ')) conds.add('keywords.cs.{${text.toLowerCase()}}');
      final up = text.toUpperCase();
      if (SellerService.formatLabels.contains(up)) conds.add('formats.cs.{$up}');

      final cats = await _c
          .from('categories')
          .select('id')
          .or('name_fr.ilike.*$text*,name_en.ilike.*$text*');
      if (cats.isNotEmpty) {
        conds.add('category_id.in.(${cats.map((r) => r['id']).join(',')})');
      }
      final sellers = await _c
          .from('seller_profiles')
          .select('user_id')
          .eq('status', 'approved')
          .ilike('shop_name', '%$text%');
      if (sellers.isNotEmpty) {
        conds.add('seller_id.in.(${sellers.map((r) => r['user_id']).join(',')})');
      }
      q = q.or(conds.join(','));
    }

    if (f.categoryId != null) q = q.eq('category_id', f.categoryId!);
    if (f.priceType == 'free') q = q.eq('price', 0);
    if (f.priceType == 'paid') q = q.gt('price', 0);
    if (f.minPrice != null) q = q.gte('price', f.minPrice!);
    if (f.maxPrice != null) q = q.lte('price', f.maxPrice!);
    if (f.format != null) q = q.contains('formats', [f.format!]);

    String col;
    bool asc = false;
    switch (f.sort) {
      case 'recent':
        col = 'created_at';
        break;
      case 'price_asc':
        col = 'price';
        asc = true;
        break;
      case 'price_desc':
        col = 'price';
        break;
      case 'rating':
        col = 'avg_rating';
        break;
      default:
        col = 'sales_count';
    }
    final from = page * pageSize;
    final rows = await q
        .order(col, ascending: asc, nullsFirst: false)
        .order('created_at', ascending: false)
        .range(from, from + pageSize - 1);
    return rows.map<Product>((r) => Product.fromRow(r)).toList();
  }

  static Future<List<String>> suggest(String query) async {
    final t = _clean(query);
    if (t.length < 2) return [];
    final rows = await _c
        .from('products')
        .select('title')
        .eq('status', 'approved')
        .ilike('title', '%$t%')
        .limit(5);
    return rows.map<String>((r) => r['title'] as String).toList();
  }
}
