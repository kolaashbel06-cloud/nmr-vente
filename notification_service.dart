import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _c = Supabase.instance.client;

/// Nombre de notifications non lues (pour la pastille de la cloche).
final ValueNotifier<int> unreadCount = ValueNotifier(0);

class AppNotification {
  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.createdAt,
    required this.isRead,
    this.body,
  });
  final String id;
  final String type;
  final String title;
  final String? body;
  final DateTime createdAt;
  final bool isRead;
}

class NotificationService {
  static bool _started = false;
  static RealtimeChannel? _channel;

  /// À appeler une fois : suit la connexion et les nouvelles notifications.
  static void watch() {
    if (_started) return;
    _started = true;
    _c.auth.onAuthStateChange.listen((_) => _refresh());
    _refresh();
  }

  static Future<void> _refresh() async {
    final uid = _c.auth.currentUser?.id;
    await _channel?.unsubscribe();
    _channel = null;
    if (uid == null) {
      unreadCount.value = 0;
      return;
    }
    await refreshCount();
    _channel = _c
        .channel('notifications-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
          callback: (_) => refreshCount(),
        )
        .subscribe();
  }

  static Future<void> refreshCount() async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final rows =
          await _c.from('notifications').select('id').eq('user_id', uid).eq('is_read', false);
      unreadCount.value = rows.length;
    } catch (_) {}
  }

  static Future<List<AppNotification>> list() async {
    final uid = _c.auth.currentUser!.id;
    final rows = await _c
        .from('notifications')
        .select('id,type,title,body,is_read,created_at')
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(50);
    return rows
        .map<AppNotification>((r) => AppNotification(
              id: r['id'] as String,
              type: r['type'] as String,
              title: r['title'] as String,
              body: r['body'] as String?,
              isRead: r['is_read'] as bool,
              createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
            ))
        .toList();
  }

  static Future<void> markAllRead() async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) return;
    await _c.from('notifications').update({'is_read': true}).eq('user_id', uid).eq('is_read', false);
    unreadCount.value = 0;
  }
}
