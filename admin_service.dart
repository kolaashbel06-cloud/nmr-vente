import 'package:supabase_flutter/supabase_flutter.dart';

final _c = Supabase.instance.client;

class PendingPayment {
  PendingPayment({
    required this.id,
    required this.method,
    required this.amount,
    required this.currency,
    required this.createdAt,
    required this.buyer,
    required this.products,
    this.txCode,
    this.proofPath,
  });
  final String id;
  final String method;
  final num amount;
  final String currency;
  final DateTime createdAt;
  final String buyer;
  final List<String> products;
  final String? txCode;
  final String? proofPath;
}

class PendingProduct {
  PendingProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.currency,
    this.coverUrl,
  });
  final String id;
  final String title;
  final String description;
  final num price;
  final String currency;
  final String? coverUrl;
}

class PendingWithdrawal {
  PendingWithdrawal({
    required this.id,
    required this.seller,
    required this.amount,
    required this.fee,
    required this.currency,
    required this.method,
    required this.number,
    required this.holder,
    required this.createdAt,
  });
  final String id;
  final String seller;
  final num amount;
  final num fee;
  final String currency;
  final String method;
  final String number;
  final String holder;
  final DateTime createdAt;
}

class ReportedReview {
  ReportedReview({
    required this.reviewId,
    required this.product,
    required this.author,
    required this.rating,
    required this.reasons,
    this.comment,
  });
  final String reviewId;
  final String product;
  final String author;
  final int rating;
  final String? comment;
  final List<String> reasons;
}

class PaidOrder {
  PaidOrder({
    required this.id,
    required this.total,
    required this.currency,
    required this.paidAt,
    required this.buyer,
    required this.products,
    this.method,
    this.txCode,
  });
  final String id;
  final num total;
  final String currency;
  final DateTime paidAt;
  final String buyer;
  final List<String> products;
  final String? method;
  final String? txCode;
}

/// Actions réservées aux administrateurs (contrôlées aussi côté serveur).
class AdminService {
  static Future<List<PendingPayment>> pendingPayments() async {
    final rows = await _c
        .from('manual_payments')
        .select(
            'id,method,tx_code,proof_path,amount,currency,created_at,profiles(display_name,username),orders(order_items(products(title)))')
        .eq('status', 'pending')
        .order('created_at', ascending: true);
    return rows.map<PendingPayment>((r) {
      final prof = r['profiles'] as Map<String, dynamic>?;
      final items = ((r['orders'] as Map<String, dynamic>?)?['order_items'] as List?) ?? [];
      final titles = <String>[];
      for (final it in items) {
        final p = (it as Map<String, dynamic>)['products'] as Map<String, dynamic>?;
        if (p != null) titles.add(p['title'] as String);
      }
      final name = (prof?['display_name'] as String?) ?? 'Acheteur';
      final user = prof?['username'] as String?;
      return PendingPayment(
        id: r['id'] as String,
        method: r['method'] as String,
        amount: r['amount'] as num,
        currency: r['currency'] as String,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
        buyer: user == null ? name : '$name (@$user)',
        products: titles,
        txCode: r['tx_code'] as String?,
        proofPath: r['proof_path'] as String?,
      );
    }).toList();
  }

  static Future<String> proofUrl(String path) =>
      _c.storage.from('payment-proofs').createSignedUrl(path, 300);

  static Future<void> confirmPayment(String id) async {
    await _c.rpc('confirm_manual_payment', params: {'p_payment_id': id});
  }

  static Future<void> rejectPayment(String id, String reason) async {
    await _c.rpc('reject_manual_payment', params: {'p_payment_id': id, 'p_reason': reason});
  }

  static Future<List<PendingProduct>> pendingProducts() async {
    final rows = await _c
        .from('products')
        .select('id,title,description,price,currency,cover_path')
        .eq('status', 'pending')
        .order('created_at', ascending: true);
    return rows.map<PendingProduct>((r) {
      final cover = r['cover_path'] as String?;
      return PendingProduct(
        id: r['id'] as String,
        title: r['title'] as String,
        description: r['description'] as String,
        price: r['price'] as num,
        currency: r['currency'] as String,
        coverUrl: cover == null ? null : _c.storage.from('previews').getPublicUrl(cover),
      );
    }).toList();
  }

  static Future<void> moderateProduct(String id, String status, {String? reason}) async {
    await _c.rpc('moderate_product',
        params: {'p_product_id': id, 'p_status': status, 'p_reason': reason});
  }

  static Future<List<PendingWithdrawal>> pendingWithdrawals() async {
    final rows = await _c
        .from('withdrawal_requests')
        .select('id,amount,fee,currency,method,account,created_at,profiles(display_name,username)')
        .eq('status', 'pending')
        .order('created_at', ascending: true);
    return rows.map<PendingWithdrawal>((r) {
      final prof = r['profiles'] as Map<String, dynamic>?;
      final acc = Map<String, dynamic>.from((r['account'] as Map?) ?? {});
      final name = (prof?['display_name'] as String?) ?? 'Vendeur';
      final user = prof?['username'] as String?;
      return PendingWithdrawal(
        id: r['id'] as String,
        seller: user == null ? name : '$name (@$user)',
        amount: r['amount'] as num,
        fee: r['fee'] as num,
        currency: r['currency'] as String,
        method: r['method'] as String,
        number: (acc['number'] as String?) ?? '',
        holder: (acc['name'] as String?) ?? '',
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
    }).toList();
  }

  static Future<void> payWithdrawal(String id, String? reference) async {
    await _c.rpc('pay_withdrawal', params: {'p_id': id, 'p_reference': reference});
  }

  static Future<void> rejectWithdrawal(String id, String reason) async {
    await _c.rpc('reject_withdrawal', params: {'p_id': id, 'p_reason': reason});
  }

  static Future<List<ReportedReview>> reportedReviews() async {
    final rows = await _c
        .from('review_reports')
        .select('reason,review_id,reviews(id,rating,comment,profiles(display_name),products(title))')
        .order('created_at', ascending: true);
    final map = <String, ReportedReview>{};
    for (final r in rows) {
      final rev = r['reviews'] as Map<String, dynamic>?;
      if (rev == null) continue;
      final id = rev['id'] as String;
      final existing = map[id];
      if (existing != null) {
        existing.reasons.add(r['reason'] as String);
      } else {
        map[id] = ReportedReview(
          reviewId: id,
          product: ((rev['products'] as Map<String, dynamic>?)?['title'] as String?) ?? 'Produit',
          author: ((rev['profiles'] as Map<String, dynamic>?)?['display_name'] as String?) ?? 'Acheteur',
          rating: (rev['rating'] as num).toInt(),
          comment: rev['comment'] as String?,
          reasons: [r['reason'] as String],
        );
      }
    }
    return map.values.toList();
  }

  static Future<void> hideReview(String id) async {
    await _c.rpc('moderate_review', params: {'p_review_id': id, 'p_hidden': true});
  }

  static Future<void> keepReview(String id) async {
    await _c.rpc('dismiss_review_reports', params: {'p_review_id': id});
  }

  static Future<List<PaidOrder>> paidOrders() async {
    final rows = await _c
        .from('orders')
        .select(
            'id,total,currency,paid_at,profiles(display_name,username),order_items(products(title)),manual_payments(method,tx_code,status)')
        .eq('status', 'paid')
        .order('paid_at', ascending: false)
        .limit(30);
    return rows.map<PaidOrder>((r) {
      final prof = r['profiles'] as Map<String, dynamic>?;
      final name = (prof?['display_name'] as String?) ?? 'Acheteur';
      final user = prof?['username'] as String?;
      final titles = <String>[];
      for (final it in (r['order_items'] as List? ?? [])) {
        final p = (it as Map<String, dynamic>)['products'] as Map<String, dynamic>?;
        if (p != null) titles.add(p['title'] as String);
      }
      Map<String, dynamic>? pay;
      for (final m in (r['manual_payments'] as List? ?? [])) {
        final mm = m as Map<String, dynamic>;
        if (mm['status'] == 'confirmed') pay = mm;
      }
      return PaidOrder(
        id: r['id'] as String,
        total: r['total'] as num,
        currency: r['currency'] as String,
        paidAt: DateTime.parse(r['paid_at'] as String).toLocal(),
        buyer: user == null ? name : '$name (@$user)',
        products: titles,
        method: pay?['method'] as String?,
        txCode: pay?['tx_code'] as String?,
      );
    }).toList();
  }

  static Future<void> refundOrder(
    String orderId, {
    required String reason,
    String? reference,
    required bool revokeAccess,
    required bool recoverFromSeller,
  }) async {
    await _c.rpc('refund_order', params: {
      'p_order_id': orderId,
      'p_reason': reason,
      'p_reference': reference,
      'p_revoke_access': revokeAccess,
      'p_recover_from_seller': recoverFromSeller,
    });
  }

  static String friendly(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('accès refusé')) return 'Action non autorisée pour ton rôle.';
    if (m.contains('solde vendeur insuffisant')) {
      return 'Le solde du vendeur est insuffisant : désactive « Déduire du solde du vendeur » pour que la plateforme absorbe le remboursement.';
    }
    if (m.contains('non remboursable')) return 'Cette commande ne peut pas être remboursée.';
    if (m.contains('motif requis')) return 'Indique un motif (3 caractères minimum).';
    if (m.contains('déjà traité')) return 'Ce paiement a déjà été traité.';
    if (m.contains('incohérent')) return 'Le montant ne correspond pas à la commande.';
    if (m.contains('socket') || m.contains('network') || m.contains('host')) {
      return 'Pas de connexion Internet.';
    }
    return 'Action impossible. Réessaie.';
  }
}
