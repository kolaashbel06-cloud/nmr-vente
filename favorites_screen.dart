import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/auth_service.dart';
import '../data/product_service.dart';
import '../data/repository.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_gate_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late Future<List<Product>> _future;
  StreamSubscription<AuthState>? _sub;

  void _reload() {
    if (mounted) setState(() => _future = ProductService.favorites());
  }

  @override
  void initState() {
    super.initState();
    _future = ProductService.favorites();
    favoritesVersion.addListener(_reload);
    _sub = AuthService.changes.listen((_) => _reload());
  }

  @override
  void dispose() {
    favoritesVersion.removeListener(_reload);
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
        children: [
          const GradientText('Favoris',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          if (AuthService.user == null) ...[
            const EmptyState(
                icon: Icons.favorite_border,
                message: 'Connecte-toi pour retrouver tes coups de cœur sur tous tes appareils.'),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
              onPressed: () async {
                await requireLogin(context);
                _reload();
              },
              child: const Text('Me connecter', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ] else
            FutureBuilder<List<Product>>(
              future: _future,
              builder: (c, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Padding(
                      padding: EdgeInsets.only(top: 60),
                      child: Center(child: CircularProgressIndicator()));
                }
                if (s.hasError) {
                  return const EmptyState(
                      icon: Icons.wifi_off, message: 'Impossible de charger tes favoris.');
                }
                final items = s.data ?? [];
                if (items.isEmpty) {
                  return const EmptyState(
                      icon: Icons.favorite_border,
                      message: 'Aucun favori pour le moment. Touche le cœur sur une création !');
                }
                return Wrap(
                  runSpacing: 14,
                  children: [for (final p in items) ProductCard(p)],
                );
              },
            ),
        ],
      ),
    );
  }
}
