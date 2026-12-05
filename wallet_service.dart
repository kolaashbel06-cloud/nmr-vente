import 'package:supabase_flutter/supabase_flutter.dart';

final _c = Supabase.instance.client;

class WalletBalance {
  WalletBalance({this.pending = 0, this.available = 0, this.blocked = 0, this.withdrawn = 0});
  final num pending;
  final num available;
  final num blocked;
  final num withdrawn;
}

class WalletRules {
  WalletRules({required this.minAmount, required this.fee, required this.holdDays});
  final num minAmount;
  final num fee;
  final int holdDays;
}

class SaleLine {
  SaleLine({
    required this.title,
    required this.unitPrice,
    required this.commissionPercent,
    required this.commissionAmount,
    required this.sellerAmount,
    required this.paidAt,
    required this.currency,
    this.releasedAt,
  });
  final String title;
  final num unitPrice;
  final num commissionPercent;
  final num commissionAmount;
  final num sellerAmount;
  final DateTime paidAt;
  final DateTime? releasedAt;
  final String currency;
}

class WithdrawalLine {
  WithdrawalLine({
    required this.id,
    required this.amount,
    required this.fee,
    required this.currency,
    required this.method,
    required this.status,
    required this.createdAt,
    this.note,
  });
  final String id;
  final num amount;
  final num fee;
  final String currency;
  final String method;
  final String status;
  final DateTime createdAt;
  final String? note;
}

class WalletService {
  static String get _uid => _c.auth.currentUser!.id;

  static Future<WalletBalance> balance() async {
    final r = await _c
        .from('wallets')
        .select()
        .eq('seller_id', _uid)
        .eq('currency', 'XOF')
        .maybeSingle();
    return WalletBalance(
      pending: (r?['pending'] as num?) ?? 0,
      available: (r?['available'] as num?) ?? 0,
      blocked: (r?['blocked'] as num?) ?? 0,
      withdrawn: (r?['withdrawn'] as num?) ?? 0,
    );
  }

  static Future<WalletRules> rules() async {
    final m = Map<String, dynamic>.from(await _c.rpc('get_wallet_rules') as Map);
    return WalletRules(
      minAmount: m['min_amount'] as num,
      fee: m['fee'] as num,
      holdDays: (m['hold_days'] as num).toInt(),
    );
  }

  static Future<List<SaleLine>> sales() async {
    final rows = await _c.rpc('my_sales') as List;
    return rows.map<SaleLine>((raw) {
      final r = Map<String, dynamic>.from(raw as Map);
      return SaleLine(
        title: r['title'] as String,
        unitPrice: r['unit_price'] as num,
        commissionPercent: (r['commission_percent'] as num?) ?? 0,
        commissionAmount: (r['commission_amount'] as num?) ?? 0,
        sellerAmount: (r['seller_amount'] as num?) ?? 0,
        paidAt: DateTime.parse(r['paid_at'] as String).toLocal(),
        releasedAt: r['released_at'] == null
            ? null
            : DateTime.parse(r['released_at'] as String).toLocal(),
        currency: r['currency'] as String,
      );
    }).toList();
  }

  static Future<List<WithdrawalLine>> withdrawals() async {
    final rows = await _c
        .from('withdrawal_requests')
        .select('id,amount,fee,currency,method,status,admin_note,created_at')
        .eq('seller_id', _uid)
        .order('created_at', ascending: false)
        .limit(20);
    return rows
        .map<WithdrawalLine>((r) => WithdrawalLine(
              id: r['id'] as String,
              amount: r['amount'] as num,
              fee: r['fee'] as num,
              currency: r['currency'] as String,
              method: r['method'] as String,
              status: r['status'] as String,
              note: r['admin_note'] as String?,
              createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
            ))
        .toList();
  }

  /// Vérification supplémentaire avant un retrait : on redemande le mot de passe.
  static Future<void> verifyPassword(String password) async {
    final email = _c.auth.currentUser?.email;
    if (email == null) throw Exception('invalid login');
    await _c.auth.signInWithPassword(email: email, password: password);
  }

  static Future<void> requestWithdrawal({
    required int amount,
    required String method,
    required String number,
    required String holder,
  }) async {
    await _c.rpc('request_withdrawal', params: {
      'p_amount': amount,
      'p_method': method,
      'p_account': {'number': number.trim(), 'name': holder.trim()},
      'p_currency': 'XOF',
    });
  }

  static Future<void> cancel(String id) async {
    await _c.rpc('cancel_withdrawal', params: {'p_id': id});
  }

  static String friendly(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('invalid login')) return 'Mot de passe incorrect.';
    if (m.contains('solde disponible')) return 'Solde disponible insuffisant.';
    if (m.contains('montant minimum')) return 'Montant inférieur au minimum de retrait.';
    if (m.contains('inférieur aux frais')) return 'Le montant doit dépasser les frais de retrait.';
    if (m.contains('déjà en cours')) return 'Tu as déjà une demande de retrait en cours.';
    if (m.contains('coordonnées')) return 'Numéro ou nom du bénéficiaire invalide.';
    if (m.contains('boutique non validée')) return 'Ta boutique n\'est pas encore validée.';
    if (m.contains('déjà traitée')) return 'Cette demande a déjà été traitée.';
    if (m.contains('socket') || m.contains('network') || m.contains('host')) {
      return 'Pas de connexion Internet.';
    }
    return 'Une erreur est survenue. Réessaie.';
  }
}
