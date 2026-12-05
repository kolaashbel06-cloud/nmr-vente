import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'repository.dart';
import 'seller_service.dart';

final _c = Supabase.instance.client;

/// Change à chaque ajout/retrait de favori pour rafraîchir l'onglet Favoris.
final ValueNotifier<int> favoritesVersion = ValueNotifier(0);

/// Change quand un achat ou un paiement est enregistré (rafraîchit la bibliothèque).
final ValueNotifier<int> libraryVersion = ValueNotifier(0);

class ProductDetail {
  ProductDetail({
    required this.id,
    required this.sellerId,
    required this.title,
    required this.description,
    required this.price,
    required this.currency,
    required this.license,
    required this.formats,
    required this.keywords,
    required this.images,
    this.promoPrice,
    this.techInfo,
    this.shopName,
    this.sales = 0,
    this.rating,
    this.reviewsCount = 0,
  });

  final String id;
  final String sellerId;
  final String title;
  final String description;
  final num price;
  final num? promoPrice;
  final String currency;
  final String license;
  final List<String> formats;
  final List<String> keywords;
  final List<String> images;
  final String? techInfo;
  final String? shopName;
  final int sales;
  final num? rating;
  final int reviewsCount;

  num get finalPrice => promoPrice ?? price;
  bool get isFree => finalPrice == 0;
}

class ProductService {
  static String? get _uid => _c.auth.currentUser?.id;

  static String _publicUrl(String path) => _c.storage.from('previews').getPublicUrl(path);

  static Future<ProductDetail> detail(String id) async {
    final r = await _c.from('products').select().eq('id', id).single();
    final prev = await _c
        .from('product_previews')
        .select('storage_path,sort_order')
        .eq('product_id', id)
        .order('sort_order', ascending: true);
    final seller = await _c
        .from('seller_profiles')
        .select('shop_name')
        .eq('user_id', r['seller_id'] as String)
        .maybeSingle();

    final images = <String>[];
    final cover = r['cover_path'] as String?;
    if (cover != null) images.add(_publicUrl(cover));
    for (final p in prev) {
      images.add(_publicUrl(p['storage_path'] as String));
    }
    List<String> strings(dynamic v) =>
        (v as List? ?? []).map((e) => e.toString()).toList();

    return ProductDetail(
      id: r['id'] as String,
      sellerId: r['seller_id'] as String,
      title: r['title'] as String,
      description: r['description'] as String,
      price: r['price'] as num,
      promoPrice: r['promo_price'] as num?,
      currency: r['currency'] as String,
      license: r['license'] as String,
      formats: strings(r['formats']),
      keywords: strings(r['keywords']),
      images: images,
      techInfo: r['tech_info'] as String?,
      shopName: seller?['shop_name'] as String?,
      sales: (r['sales_count'] as num?)?.toInt() ?? 0,
      rating: r['avg_rating'] as num?,
      reviewsCount: (r['reviews_count'] as num?)?.toInt() ?? 0,
    );
  }

  // ---------- Favoris ----------
  static Future<bool> isFavorite(String productId) async {
    if (_uid == null) return false;
    final r = await _c
        .from('favorites')
        .select('product_id')
        .eq('user_id', _uid!)
        .eq('product_id', productId)
        .maybeSingle();
    return r != null;
  }

  static Future<void> setFavorite(String productId, bool on) async {
    if (on) {
      await _c.from('favorites').upsert({'user_id': _uid, 'product_id': productId});
    } else {
      await _c.from('favorites').delete().eq('user_id', _uid!).eq('product_id', productId);
    }
    favoritesVersion.value++;
  }

  static Future<List<Product>> favorites() async {
    if (_uid == null) return [];
    final rows = await _c
        .from('favorites')
        .select(
            'created_at, products(id,title,price,promo_price,currency,cover_path,sales_count,avg_rating,status)')
        .eq('user_id', _uid!)
        .order('created_at', ascending: false);
    final out = <Product>[];
    for (final r in rows) {
      final p = r['products'];
      if (p is Map<String, dynamic> && p['status'] == 'approved') {
        out.add(Product.fromRow(p));
      }
    }
    return out;
  }

  // ---------- Achat ----------
  static Future<bool> owns(String productId) async {
    if (_uid == null) return false;
    final r = await _c
        .from('purchases')
        .select('id')
        .eq('user_id', _uid!)
        .eq('product_id', productId)
        .eq('revoked', false)
        .maybeSingle();
    return r != null;
  }

  static Future<String> createOrder(String productId) async {
    final r = await _c.rpc('create_order', params: {
      'p_product_ids': [productId]
    });
    return r as String;
  }

  static Future<void> claimFree(String productId) async {
    await _c.rpc('claim_free_product', params: {'p_product_id': productId});
    libraryVersion.value++;
  }

  static Future<Map<String, dynamic>> paymentInfo() async {
    final r = await _c.rpc('get_payment_info');
    return Map<String, dynamic>.from(r as Map);
  }

  static Future<void> submitManualPayment({
    required String orderId,
    required String method,
    String? txCode,
    File? proof,
    String? proofExt,
  }) async {
    String? proofPath;
    if (proof != null && proofExt != null) {
      proofPath = '$_uid/${orderId}_${DateTime.now().millisecondsSinceEpoch}.$proofExt';
      await _c.storage.from('payment-proofs').upload(proofPath, proof,
          fileOptions: FileOptions(contentType: SellerService.imageMime[proofExt]!));
    }
    await _c.rpc('submit_manual_payment', params: {
      'p_order_id': orderId,
      'p_method': method,
      'p_tx_code': txCode,
      'p_proof_path': proofPath,
    });
    libraryVersion.value++;
  }

  static Future<void> report(String productId, String reason) async {
    await _c.from('product_reports').insert({
      'reporter_id': _uid,
      'product_id': productId,
      'reason': reason,
    });
  }

  static String friendly(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('duplicate') || m.contains('unique')) {
      return 'Ce code de transaction a déjà été utilisé.';
    }
    if (m.contains('déjà acquis')) return 'Tu possèdes déjà ce produit.';
    if (m.contains('propre produit')) return 'Tu ne peux pas acheter ton propre produit.';
    if (m.contains('code de transaction')) return 'Saisis le code de transaction reçu par SMS.';
    if (m.contains('reçu requis')) return 'Ajoute la capture d\'écran du reçu.';
    if (m.contains('socket') || m.contains('network') || m.contains('host')) {
      return 'Pas de connexion Internet.';
    }
    return 'Une erreur est survenue. Réessaie.';
  }
}
