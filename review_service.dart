import 'package:supabase_flutter/supabase_flutter.dart';

final _c = Supabase.instance.client;

class ReviewItem {
  ReviewItem({
    required this.id,
    required this.userId,
    required this.author,
    required this.rating,
    required this.createdAt,
    this.comment,
  });
  final String id;
  final String userId;
  final String author;
  final int rating;
  final String? comment;
  final DateTime createdAt;
}

class ReviewService {
  static String? get _uid => _c.auth.currentUser?.id;

  static Future<List<ReviewItem>> list(String productId) async {
    final rows = await _c
        .from('reviews')
        .select('id,user_id,rating,comment,created_at,profiles(display_name)')
        .eq('product_id', productId)
        .eq('is_hidden', false)
        .order('created_at', ascending: false)
        .limit(30);
    return rows.map<ReviewItem>((r) {
      final prof = r['profiles'] as Map<String, dynamic>?;
      return ReviewItem(
        id: r['id'] as String,
        userId: r['user_id'] as String,
        author: (prof?['display_name'] as String?) ?? 'Acheteur',
        rating: (r['rating'] as num).toInt(),
        comment: r['comment'] as String?,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
    }).toList();
  }

  static Future<ReviewItem?> mine(String productId) async {
    if (_uid == null) return null;
    final r = await _c
        .from('reviews')
        .select('id,user_id,rating,comment,created_at')
        .eq('product_id', productId)
        .eq('user_id', _uid!)
        .maybeSingle();
    if (r == null) return null;
    return ReviewItem(
      id: r['id'] as String,
      userId: r['user_id'] as String,
      author: 'Moi',
      rating: (r['rating'] as num).toInt(),
      comment: r['comment'] as String?,
      createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    );
  }

  static Future<void> submit(String productId, int rating, String comment) async {
    await _c.rpc('submit_review',
        params: {'p_product_id': productId, 'p_rating': rating, 'p_comment': comment});
  }

  static Future<void> report(String reviewId, String reason) async {
    await _c.from('review_reports').insert({
      'review_id': reviewId,
      'reporter_id': _uid,
      'reason': reason,
    });
  }

  static String friendly(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('achat requis')) return 'Seuls les acheteurs peuvent laisser un avis.';
    if (m.contains('duplicate') || m.contains('unique')) return 'Tu as déjà signalé cet avis.';
    if (m.contains('socket') || m.contains('network') || m.contains('host')) {
      return 'Pas de connexion Internet.';
    }
    return 'Une erreur est survenue. Réessaie.';
  }
}
