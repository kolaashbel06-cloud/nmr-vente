import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../theme/app_theme.dart';

String money(num v, String cur) {
  final s = v.round().toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (m) => ' ',
      );
  return cur == 'XOF' ? '$s FCFA' : '$s $cur';
}

class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => Brand.hero.createShader(r),
        child: Text(text,
            style: (style ?? const TextStyle()).copyWith(color: Colors.white)),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, this.color, {super.key});
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 7,
          height: 26,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(4)),
        ),
        const SizedBox(width: 10),
        Text(title,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
      ]);
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 18),
        padding: const EdgeInsets.all(22),
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Brand.violet.withAlpha(110), width: 1.5),
          color: Brand.violet.withAlpha(25),
        ),
        child: Column(children: [
          Icon(icon, size: 38, color: Brand.magenta),
          const SizedBox(height: 10),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}

class ProductCard extends StatelessWidget {
  const ProductCard(this.p, {super.key});
  final Product p;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return GestureDetector(
      onTap: () => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(p.title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(p.isFree ? 'GRATUIT' : money(p.finalPrice, p.currency),
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Brand.orange)),
            const SizedBox(height: 8),
            const Text('La fiche détaillée arrive à une prochaine étape.'),
          ]),
        ),
      ),
      child: Container(
        width: 170,
        margin: const EdgeInsets.only(right: 14),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Brand.magenta.withAlpha(110), width: 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
              child: AspectRatio(
                aspectRatio: 1,
                child: p.coverUrl == null
                    ? Container(
                        decoration: const BoxDecoration(gradient: Brand.hero),
                        child: const Icon(Icons.image,
                            color: Colors.white, size: 40))
                    : CachedNetworkImage(
                        imageUrl: p.coverUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            Container(color: Brand.violet.withAlpha(40)),
                        errorWidget: (_, __, ___) =>
                            const Icon(Icons.broken_image),
                      ),
              ),
            ),
            if (p.isFree)
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                      color: Brand.yellow,
                      borderRadius: BorderRadius.circular(10)),
                  child: const Text('GRATUIT',
                      style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.w900,
                          fontSize: 11)),
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(p.isFree ? 'Gratuit' : money(p.finalPrice, p.currency),
                  style: const TextStyle(
                      color: Brand.orange, fontWeight: FontWeight.w900)),
            ]),
          ),
        ]),
      ),
    );
  }
}
