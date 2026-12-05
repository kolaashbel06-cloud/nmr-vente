import 'package:flutter/material.dart';
import '../data/auth_service.dart';
import '../data/review_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_gate_screen.dart';

/// Section « Avis » de la fiche produit.
class ReviewsSection extends StatefulWidget {
  const ReviewsSection({
    super.key,
    required this.productId,
    required this.owned,
    required this.rating,
    required this.count,
  });
  final String productId;
  final bool owned;
  final num? rating;
  final int count;
  @override
  State<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<ReviewsSection> {
  late Future<List<dynamic>> _future;

  Future<List<dynamic>> _load() => Future.wait<dynamic>([
        ReviewService.list(widget.productId),
        ReviewService.mine(widget.productId),
      ]);

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  void _reload() => setState(() => _future = _load());

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  Future<void> _write(ReviewItem? mine) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReviewSheet(productId: widget.productId, existing: mine),
    );
    if (ok == true && mounted) {
      _toast('Merci pour ton avis !');
      _reload();
    }
  }

  Future<void> _report(ReviewItem r) async {
    if (!await requireLogin(context) || !mounted) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Signaler cet avis'),
        children: [
          for (final x in const ['Propos injurieux', 'Faux avis ou spam', 'Hors sujet', 'Autre'])
            SimpleDialogOption(onPressed: () => Navigator.pop(context, x), child: Text(x)),
        ],
      ),
    );
    if (reason == null) return;
    try {
      await ReviewService.report(r.id, reason);
      if (mounted) _toast('Merci, l\'avis a été signalé.');
    } catch (e) {
      if (mounted) _toast(ReviewService.friendly(e));
    }
  }

  Widget _stars(int n, {double size = 18}) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(i <= n ? Icons.star : Icons.star_border, size: size, color: Brand.yellow),
      ]);

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 26, 18, 0),
      child: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (c, s) {
          final reviews = s.data != null ? s.data![0] as List<ReviewItem> : <ReviewItem>[];
          final mine = s.data != null ? s.data![1] as ReviewItem? : null;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: SectionTitle('Avis', Brand.yellow)),
              if (widget.rating != null) ...[
                const Icon(Icons.star, color: Brand.yellow),
                const SizedBox(width: 4),
                Text('${widget.rating!.toStringAsFixed(1)}  (${widget.count})',
                    style: const TextStyle(fontWeight: FontWeight.w900)),
              ],
            ]),
            const SizedBox(height: 12),
            if (widget.owned)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Brand.yellow, width: 2),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: s.connectionState == ConnectionState.done ? () => _write(mine) : null,
                icon: const Icon(Icons.rate_review, color: Brand.yellow),
                label: Text(mine == null ? 'Donner mon avis' : 'Modifier mon avis',
                    style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            const SizedBox(height: 10),
            if (s.connectionState != ConnectionState.done)
              const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
            else if (reviews.isEmpty)
              const EmptyState(
                  icon: Icons.reviews_outlined,
                  message: 'Aucun avis pour le moment. Sois le premier après ton achat !')
            else
              for (final r in reviews)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Brand.yellow.withAlpha(120), width: 1.4),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      _stars(r.rating),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text('${r.author} • ${_date(r.createdAt)}',
                              style: const TextStyle(fontSize: 12))),
                      if (r.userId != AuthService.user?.id)
                        InkWell(
                          onTap: () => _report(r),
                          child: const Padding(
                              padding: EdgeInsets.all(4), child: Icon(Icons.flag_outlined, size: 18)),
                        ),
                    ]),
                    if (r.comment != null) ...[
                      const SizedBox(height: 6),
                      Text(r.comment!),
                    ],
                  ]),
                ),
          ]);
        },
      ),
    );
  }
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.productId, this.existing});
  final String productId;
  final ReviewItem? existing;
  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  late int _rating;
  late final TextEditingController _comment;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _rating = widget.existing?.rating ?? 0;
    _comment = TextEditingController(text: widget.existing?.comment ?? '');
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Choisis une note de 1 à 5 étoiles.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await ReviewService.submit(widget.productId, _rating, _comment.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(ReviewService.friendly(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(22, 0, 22, MediaQuery.of(context).viewInsets.bottom + 22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Ton avis', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 38,
                onPressed: () => setState(() => _rating = i),
                icon: Icon(i <= _rating ? Icons.star : Icons.star_border, color: Brand.yellow),
              ),
          ]),
          TextField(
            controller: _comment,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
                labelText: 'Commentaire (facultatif)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
              onPressed: _busy ? null : _send,
              child: _busy
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Publier', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
        ]),
      );
}
