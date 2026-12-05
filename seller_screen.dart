import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../data/seller_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'product_form_screen.dart';
import 'wallet_screen.dart';

class SellerScreen extends StatefulWidget {
  const SellerScreen({super.key});
  @override
  State<SellerScreen> createState() => _SellerScreenState();
}

class _SellerScreenState extends State<SellerScreen> {
  late Future<List<SellerProduct>> _future;

  @override
  void initState() {
    super.initState();
    _future = SellerService.myProducts();
  }

  void _reload() => setState(() => _future = SellerService.myProducts());

  Future<void> _newProduct() async {
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => const ProductFormScreen()));
    if (ok == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Produit envoyé en validation. Tu seras notifié.')));
    }
  }

  (String, Color) _status(String s) {
    switch (s) {
      case 'approved':
        return ('En ligne', Brand.cyan);
      case 'pending':
        return ('En attente de validation', Brand.yellow);
      case 'rejected':
        return ('Refusé', Colors.redAccent);
      case 'suspended':
        return ('Suspendu', Colors.redAccent);
      case 'archived':
        return ('Archivé', Colors.grey);
      default:
        return ('Brouillon', Colors.grey);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon espace vendeur',
            style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.magenta,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Publier un produit',
            style: TextStyle(fontWeight: FontWeight.w900)),
        onPressed: _newProduct,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await _future;
        },
        child: FutureBuilder<List<SellerProduct>>(
          future: _future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) {
              return ListView(children: const [
                SizedBox(height: 80),
                EmptyState(
                    icon: Icons.wifi_off,
                    message: 'Impossible de charger tes produits. Tire vers le bas.'),
              ]);
            }
            final items = s.data ?? [];
            final online = items.where((p) => p.status == 'approved').length;
            final pending = items.where((p) => p.status == 'pending').length;
            final sales = items.fold<int>(0, (a, p) => a + p.sales);
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 100),
              children: [
                Row(children: [
                  _stat('En ligne', '$online', Brand.cyan),
                  const SizedBox(width: 10),
                  _stat('En attente', '$pending', Brand.yellow),
                  const SizedBox(width: 10),
                  _stat('Ventes', '$sales', Brand.magenta),
                ]),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    side: const BorderSide(color: Brand.cyan, width: 2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  icon: const Icon(Icons.account_balance_wallet, color: Brand.cyan),
                  label: const Text('Mon portefeuille et mes retraits',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const WalletScreen())),
                ),
                const SizedBox(height: 22),
                const SectionTitle('Mes produits', Brand.orange),
                const SizedBox(height: 14),
                if (items.isEmpty)
                  const EmptyState(
                      icon: Icons.inventory_2_outlined,
                      message: 'Aucun produit pour le moment. Publie ta première création !'),
                for (final p in items) _card(p),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: color.withAlpha(35),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color, width: 2),
          ),
          child: Column(children: [
            Text(value,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ]),
        ),
      );

  Widget _card(SellerProduct p) {
    final (label, color) = _status(p.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(160), width: 1.6),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 76,
            height: 76,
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
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 4),
            Text(p.price == 0 ? 'Gratuit' : money(p.price, p.currency),
                style: const TextStyle(color: Brand.orange, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                  color: color.withAlpha(50), borderRadius: BorderRadius.circular(10)),
              child: Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ),
            if (p.status == 'rejected' && p.reason != null) ...[
              const SizedBox(height: 6),
              Text('Motif : ${p.reason}', style: const TextStyle(fontSize: 12)),
            ],
          ]),
        ),
      ]),
    );
  }
}
