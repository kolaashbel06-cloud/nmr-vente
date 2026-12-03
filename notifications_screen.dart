import 'package:flutter/material.dart';
import '../data/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<AppNotification>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<AppNotification>> _load() async {
    final list = await NotificationService.list();
    await NotificationService.markAllRead();
    return list;
  }

  IconData _icon(String type) {
    if (type.startsWith('product_')) return Icons.inventory_2;
    switch (type) {
      case 'sale':
        return Icons.sell;
      case 'payment_success':
        return Icons.check_circle;
      case 'payment_rejected':
        return Icons.cancel;
      case 'manual_payment':
        return Icons.payments;
      default:
        return Icons.notifications;
    }
  }

  String _ago(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'à l\'instant';
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
    return 'il y a ${diff.inDays} j';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      body: FutureBuilder<List<AppNotification>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return const Center(
                child: EmptyState(icon: Icons.wifi_off, message: 'Impossible de charger.'));
          }
          final items = s.data ?? [];
          if (items.isEmpty) {
            return const Center(
                child: EmptyState(
                    icon: Icons.notifications_none, message: 'Aucune notification pour le moment.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 30),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final n = items[i];
              final color = Brand.accents[i % Brand.accents.length];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: n.isRead ? null : color.withAlpha(30),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: color.withAlpha(n.isRead ? 80 : 200), width: 1.6),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(_icon(n.type), color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(n.title, style: const TextStyle(fontWeight: FontWeight.w900)),
                      if (n.body != null) Text(n.body!),
                      const SizedBox(height: 4),
                      Text(_ago(n.createdAt), style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}
