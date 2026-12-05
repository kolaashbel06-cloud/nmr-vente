import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../data/auth_service.dart';
import '../data/product_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_gate_screen.dart';
import 'payment_screen.dart';
import 'product_reviews_screen.dart';

const _licenses = {
  'personal': 'Personnelle (usage non commercial)',
  'commercial': 'Commerciale',
  'extended': 'Étendue',
};

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.productId});
  final String productId;
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Future<ProductDetail> _future;
  bool _fav = false;
  bool _owned = false;
  bool _busy = false;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<ProductDetail> _load() async {
    final d = await ProductService.detail(widget.productId);
    final fav = await ProductService.isFavorite(widget.productId);
    final owned = await ProductService.owns(widget.productId);
    if (mounted) {
      setState(() {
        _fav = fav;
        _owned = owned;
      });
    }
    return d;
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  Future<void> _toggleFav() async {
    if (!await requireLogin(context) || !mounted) return;
    try {
      await ProductService.setFavorite(widget.productId, !_fav);
      if (mounted) setState(() => _fav = !_fav);
    } catch (e) {
      _toast(ProductService.friendly(e));
    }
  }

  Future<void> _buy(ProductDetail d) async {
    if (!await requireLogin(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      if (d.isFree) {
        await ProductService.claimFree(d.id);
        if (mounted) {
          setState(() => _owned = true);
          _toast('Ajouté à ta bibliothèque !');
        }
      } else {
        final orderId = await ProductService.createOrder(d.id);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PaymentScreen(
                orderId: orderId, amount: d.finalPrice, currency: d.currency, title: d.title),
          ),
        );
      }
    } catch (e) {
      if (mounted) _toast(ProductService.friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() async {
    if (!await requireLogin(context) || !mounted) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Signaler ce produit'),
        children: [
          for (final r in const [
            'Création volée ou sans droits',
            'Ne correspond pas à la description',
            'Contenu inapproprié',
            'Autre problème',
          ])
            SimpleDialogOption(onPressed: () => Navigator.pop(context, r), child: Text(r)),
        ],
      ),
    );
    if (reason == null) return;
    try {
      await ProductService.report(widget.productId, reason);
      if (mounted) _toast('Merci, ton signalement a été envoyé.');
    } catch (e) {
      if (mounted) _toast(ProductService.friendly(e));
    }
  }

  void _openGallery(List<String> images, int start) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: PageView.builder(
            controller: PageController(initialPage: start),
            itemCount: images.length,
            itemBuilder: (_, i) => InteractiveViewer(
              maxScale: 5,
              child: Center(child: CachedNetworkImage(imageUrl: images[i], fit: BoxFit.contain)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ProductDetail>(
      future: _future,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) {
          return Scaffold(
              appBar: AppBar(backgroundColor: Colors.transparent),
              body: const Center(child: CircularProgressIndicator()));
        }
        if (s.hasError || s.data == null) {
          return Scaffold(
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: const Center(
                child: EmptyState(icon: Icons.search_off, message: 'Produit introuvable.')),
          );
        }
        final d = s.data!;
        final mine = d.sellerId == AuthService.user?.id;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            actions: [
              IconButton(
                icon: Icon(_fav ? Icons.favorite : Icons.favorite_border,
                    color: Brand.magenta),
                onPressed: _toggleFav,
              ),
              PopupMenuButton<int>(
                onSelected: (_) => _report(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 1, child: Text('Signaler ce produit')),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _gallery(d),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.title,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(d.isFree ? 'Gratuit' : money(d.finalPrice, d.currency),
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w900, color: Brand.orange)),
                    if (d.promoPrice != null) ...[
                      const SizedBox(width: 10),
                      Text(money(d.price, d.currency),
                          style: const TextStyle(decoration: TextDecoration.lineThrough)),
                    ],
                  ]),
                  const SizedBox(height: 10),
                  if (d.shopName != null)
                    Row(children: [
                      const Icon(Icons.storefront, color: Brand.cyan, size: 20),
                      const SizedBox(width: 6),
                      Text('par ${d.shopName}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      const Spacer(),
                      if (d.sales > 0) Text('${d.sales} vente${d.sales > 1 ? 's' : ''}'),
                    ]),
                  const SizedBox(height: 20),
                  const SectionTitle('Description', Brand.magenta),
                  const SizedBox(height: 10),
                  Text(d.description, style: const TextStyle(height: 1.4)),
                  const SizedBox(height: 22),
                  const SectionTitle('Détails', Brand.orange),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    for (final f in d.formats)
                      Chip(
                        label: Text(f, style: const TextStyle(fontWeight: FontWeight.w800)),
                        backgroundColor: Brand.violet.withAlpha(70),
                        side: const BorderSide(color: Brand.violet),
                      ),
                  ]),
                  const SizedBox(height: 10),
                  Text('Licence : ${_licenses[d.license] ?? d.license}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (d.techInfo != null) ...[
                    const SizedBox(height: 8),
                    Text('Infos techniques : ${d.techInfo}'),
                  ],
                  if (d.keywords.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      for (final k in d.keywords)
                        Text('#$k', style: const TextStyle(color: Brand.cyan)),
                    ]),
                  ],
                ]),
              ),
              ReviewsSection(
                key: ValueKey('reviews-${d.id}-$_owned'),
                productId: d.id,
                owned: _owned,
                rating: d.rating,
                count: d.reviewsCount,
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.magenta,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: (_busy || _owned || mine) ? null : () => _buy(d),
                  child: _busy
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          mine
                              ? 'C\'est ton produit'
                              : _owned
                                  ? 'Déjà dans ta bibliothèque'
                                  : d.isFree
                                      ? 'Obtenir gratuitement'
                                      : 'Acheter • ${money(d.finalPrice, d.currency)}',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _gallery(ProductDetail d) {
    if (d.images.isEmpty) {
      return Container(
        height: 260,
        decoration: const BoxDecoration(gradient: Brand.hero),
        child: const Icon(Icons.image, size: 60, color: Colors.white),
      );
    }
    return SizedBox(
      height: 320,
      child: Stack(children: [
        PageView.builder(
          itemCount: d.images.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => _openGallery(d.images, i),
            child: CachedNetworkImage(
              imageUrl: d.images[i],
              fit: BoxFit.cover,
              width: double.infinity,
              placeholder: (_, __) => Container(color: Brand.violet.withAlpha(40)),
              errorWidget: (_, __, ___) => const Icon(Icons.broken_image),
            ),
          ),
        ),
        Positioned(
          right: 14,
          bottom: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: Colors.black54, borderRadius: BorderRadius.circular(12)),
            child: Text('${_page + 1}/${d.images.length}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ),
      ]),
    );
  }
}
