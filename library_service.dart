import 'package:supabase_flutter/supabase_flutter.dart';

final _c = Supabase.instance.client;

class OwnedProduct {
  OwnedProduct({
    required this.productId,
    required this.title,
    required this.license,
    required this.acquiredAt,
    this.coverUrl,
  });
  final String productId;
  final String title;
  final String license;
  final DateTime acquiredAt;
  final String? coverUrl;
}

class PaymentStatus {
  PaymentStatus({
    required this.status,
    required this.amount,
    required this.currency,
    required this.titles,
    this.note,
  });
  final String status;
  final num amount;
  final String currency;
  final List<String> titles;
  final String? note;
}

class LibraryService {
  static String? get _uid => _c.auth.currentUser?.id;

  static Future<List<OwnedProduct>> purchases() async {
    if (_uid == null) return [];
    final rows = await _c
        .from('purchases')
        .select('created_at, license, products(id,title,cover_path)')
        .eq('user_id', _uid!)
        .eq('revoked', false)
        .order('created_at', ascending: false);
    final out = <OwnedProduct>[];
    for (final r in rows) {
      final p = r['products'];
      if (p is! Map<String, dynamic>) continue;
      final cover = p['cover_path'] as String?;
      out.add(OwnedProduct(
        productId: p['id'] as String,
        title: p['title'] as String,
        license: r['license'] as String,
        acquiredAt: DateTime.parse(r['created_at'] as String).toLocal(),
        coverUrl: cover == null ? null : _c.storage.from('previews').getPublicUrl(cover),
      ));
    }
    return out;
  }

  /// Paiements en vérification ou refusés (les confirmés deviennent des achats).
  static Future<List<PaymentStatus>> openPayments() async {
    if (_uid == null) return [];
    final rows = await _c
        .from('manual_payments')
        .select('status,amount,currency,admin_note,orders(order_items(products(title)))')
        .eq('buyer_id', _uid!)
        .neq('status', 'confirmed')
        .order('created_at', ascending: false)
        .limit(10);
    return rows.map<PaymentStatus>((r) {
      final items = ((r['orders'] as Map<String, dynamic>?)?['order_items'] as List?) ?? [];
      final titles = <String>[];
      for (final it in items) {
        final p = (it as Map<String, dynamic>)['products'] as Map<String, dynamic>?;
        if (p != null) titles.add(p['title'] as String);
      }
      return PaymentStatus(
        status: r['status'] as String,
        amount: r['amount'] as num,
        currency: r['currency'] as String,
        titles: titles,
        note: r['admin_note'] as String?,
      );
    }).toList();
  }

  /// Lien de téléchargement temporaire (60 s), accordé seulement si l'achat existe.
  static Future<String> downloadUrl(String productId) async {
    final files = await _c
        .from('product_files')
        .select('id,storage_path,file_name,version')
        .eq('product_id', productId)
        .order('version', ascending: false)
        .limit(1);
    if (files.isEmpty) throw Exception('Fichier introuvable');
    final f = files.first;
    final url = await _c.storage
        .from('product-files')
        .createSignedUrl(f['storage_path'] as String, 60);
    await _c.from('downloads').insert({
      'user_id': _uid,
      'product_id': productId,
      'file_id': f['id'],
    });
    return url;
  }
}
