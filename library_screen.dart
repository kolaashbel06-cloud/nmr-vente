import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/auth_service.dart';
import '../data/library_service.dart';
import '../data/product_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_gate_screen.dart';
import 'product_detail_screen.dart';

const _licenseLabels = {
  'personal': 'Licence personnelle',
  'commercial': 'Licence commerciale',
  'extended': 'Licence étendue',
};

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late Future<List<dynamic>> _future;
  StreamSubscription<AuthState>? _sub;
  String? _downloading;

  Future<List<dynamic>> _load() =>
      Future.wait<dynamic>([LibraryService.purchases(), LibraryService.openPayments()]);

  void _reload() {
    if (mounted) setState(() => _future = _load());
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
    libraryVersion.addListener(_reload);
    _sub = AuthService.changes.listen((_) => _reload());
  }

  @override
  void dispose() {
    libraryVersion.removeListener(_reload);
    _sub?.cancel();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  Future<void> _download(OwnedProduct p) async {
    setState(() => _downloading = p.productId);
    try {
      final url = await LibraryService.downloadUrl(p.productId);
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok && mounted) _toast('Impossible d\'ouvrir le téléchargement.');
    } catch (e) {
      if (mounted) _toast('Téléchargement impossible. Réessaie.');
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await _future;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
          children: [
            const GradientText('Bibliothèque',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
            const SizedBox(height: 18),
            if (AuthService.user == null) ...[
              const EmptyState(
                  icon: Icons.download_for_offline,
                  message: 'Connecte-toi pour retrouver tes achats et les télécharger.'),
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
              FutureBuilder<List<dynamic>>(
                future: _future,
                builder: (c, s) {
                  if (s.connectionState != ConnectionState.done) {
                    return const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator()));
                  }
                  if (s.hasError) {
                    return const EmptyState(
                        icon: Icons.wifi_off, message: 'Impossible de charger ta bibliothèque.');
                  }
                  final owned = s.data![0] as List<OwnedProduct>;
                  final open = s.data![1] as List<PaymentStatus>;
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (open.isNotEmpty) ...[
                      const SectionTitle('Paiements en cours', Brand.yellow),
                      const SizedBox(height: 12),
                      for (final p in open) _paymentCard(p),
                      const SizedBox(height: 22),
                    ],
                    const SectionTitle('Mes achats', Brand.magenta),
                    const SizedBox(height: 12),
                    if (owned.isEmpty)
                      const EmptyState(
                          icon: Icons.inventory_2_outlined,
                          message: 'Aucun achat pour le moment.'),
                    for (final p in owned) _ownedCard(p),
                  ]);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _paymentCard(PaymentStatus p) {
    final rejected = p.status == 'rejected';
    final color = rejected ? Colors.redAccent : Brand.yellow;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color, width: 1.6),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p.titles.isEmpty ? 'Commande' : p.titles.join(', '),
            style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(money(p.amount, p.currency), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(rejected
            ? 'Paiement refusé${p.note == null ? '' : ' : ${p.note}'}'
            : 'En cours de vérification…'),
      ]),
    );
  }

  Widget _ownedCard(OwnedProduct p) {
    final busy = _downloading == p.productId;
    return GestureDetector(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: p.productId))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Brand.magenta.withAlpha(110), width: 1.5),
        ),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 70,
              height: 70,
              child: p.coverUrl == null
                  ? Container(
                      decoration: const BoxDecoration(gradient: Brand.hero),
                      child: const Icon(Icons.image, color: Colors.white))
                  : CachedNetworkImage(imageUrl: p.coverUrl!, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              Text(_licenseLabels[p.license] ?? p.license, style: const TextStyle(fontSize: 12)),
              Text('Acquis le ${p.acquiredAt.day.toString().padLeft(2, '0')}/${p.acquiredAt.month.toString().padLeft(2, '0')}/${p.acquiredAt.year}',
                  style: const TextStyle(fontSize: 12)),
            ]),
          ),
          IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: Brand.magenta),
            onPressed: busy ? null : () => _download(p),
            icon: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : const Icon(Icons.download, color: Colors.white),
          ),
        ]),
      ),
    );
  }
}
