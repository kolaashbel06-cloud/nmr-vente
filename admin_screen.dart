import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ticket_thread_screen.dart';
import '../data/admin_service.dart';
import '../data/support_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key, required this.roles});
  final List<String> roles;

  @override
  Widget build(BuildContext context) {
    final isSuper = roles.contains('super_admin');
    final showPayments = isSuper || roles.contains('finance_admin');
    final showProducts = isSuper || roles.contains('moderator');
    final showSupport = isSuper || roles.contains('support');
    final tabs = <Tab>[
      if (showPayments) const Tab(text: 'Paiements'),
      if (showPayments) const Tab(text: 'Retraits'),
      if (showPayments) const Tab(text: 'Commandes'),
      if (showProducts) const Tab(text: 'Produits'),
      if (showProducts) const Tab(text: 'Avis'),
      if (showSupport) const Tab(text: 'Support'),
    ];
    final views = <Widget>[
      if (showPayments) const _PaymentsTab(),
      if (showPayments) const _WithdrawalsTab(),
      if (showPayments) const _OrdersTab(),
      if (showProducts) const _ProductsTab(),
      if (showProducts) const _ReviewsTab(),
      if (showSupport) const _SupportTab(),
    ];
    if (tabs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Administration')),
        body: const Center(
            child: EmptyState(
                icon: Icons.lock, message: 'Ton rôle n\'a pas encore d\'écran dédié.')),
      );
    }
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Administration', style: TextStyle(fontWeight: FontWeight.w900)),
          backgroundColor: Colors.transparent,
          bottom: TabBar(tabs: tabs, indicatorColor: Brand.magenta),
        ),
        body: TabBarView(children: views),
      ),
    );
  }
}

void _toast(BuildContext c, String m) => ScaffoldMessenger.of(c)
    .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

Future<String?> _askReason(BuildContext context, String title) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        maxLines: 2,
        decoration: const InputDecoration(hintText: 'Motif (visible par la personne)'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            if (ctrl.text.trim().length >= 3) Navigator.pop(context, ctrl.text.trim());
          },
          child: const Text('Valider'),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- Paiements
class _PaymentsTab extends StatefulWidget {
  const _PaymentsTab();
  @override
  State<_PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<_PaymentsTab> {
  late Future<List<PendingPayment>> _future;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _future = AdminService.pendingPayments();
  }

  void _reload() => setState(() => _future = AdminService.pendingPayments());

  Future<void> _showProof(PendingPayment p) async {
    try {
      final url = await AdminService.proofUrl(p.proofPath!);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => Dialog(
          child: InteractiveViewer(child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain)),
        ),
      );
    } catch (e) {
      if (mounted) _toast(context, 'Impossible d\'ouvrir le reçu.');
    }
  }

  Future<void> _confirm(PendingPayment p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmer le paiement ?'),
        content: Text(
            'As-tu bien reçu ${money(p.amount, p.currency)} sur ton compte ${p.method == 'wave' ? 'Wave' : 'Orange Money'} ? '
            'Le produit sera livré à l\'acheteur et le vendeur crédité.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Non')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Oui, confirmer')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = p.id);
    try {
      await AdminService.confirmPayment(p.id);
      if (mounted) _toast(context, 'Paiement confirmé.');
      _reload();
    } catch (e) {
      if (mounted) _toast(context, AdminService.friendly(e));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _reject(PendingPayment p) async {
    final reason = await _askReason(context, 'Refuser le paiement');
    if (reason == null) return;
    setState(() => _busyId = p.id);
    try {
      await AdminService.rejectPayment(p.id, reason);
      if (mounted) _toast(context, 'Paiement refusé.');
      _reload();
    } catch (e) {
      if (mounted) _toast(context, AdminService.friendly(e));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<PendingPayment>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return ListView(children: const [
              SizedBox(height: 60),
              EmptyState(icon: Icons.wifi_off, message: 'Chargement impossible. Tire vers le bas.'),
            ]);
          }
          final items = s.data ?? [];
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              if (items.isEmpty)
                const EmptyState(
                    icon: Icons.check_circle_outline, message: 'Aucun paiement à vérifier.'),
              for (final p in items) _card(p),
            ],
          );
        },
      ),
    );
  }

  Widget _card(PendingPayment p) {
    final busy = _busyId == p.id;
    final suspicious = p.txCode != null && (p.txCode!.contains('*') || p.txCode!.contains('#'));
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Brand.yellow, width: 1.8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(money(p.amount, p.currency),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Brand.orange)),
        const SizedBox(height: 4),
        Text(p.products.isEmpty ? 'Commande' : p.products.join(', '),
            style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Acheteur : ${p.buyer}'),
        Text('Réseau : ${p.method == 'wave' ? 'Wave' : 'Orange Money'}'),
        if (p.txCode != null) SelectableText('Code de transaction : ${p.txCode}'),
        if (suspicious)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('⚠ Ce code ressemble à un code USSD, pas à un code de transaction.',
                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800)),
          ),
        const SizedBox(height: 12),
        if (p.proofPath != null)
          OutlinedButton.icon(
            onPressed: () => _showProof(p),
            icon: const Icon(Icons.receipt_long),
            label: const Text('Voir le reçu'),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.redAccent)),
              onPressed: busy ? null : () => _reject(p),
              child: const Text('Refuser', style: TextStyle(color: Colors.redAccent)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
              onPressed: busy ? null : () => _confirm(p),
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Text('Confirmer'),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        const Text('Vérifie d\'abord dans ton compte que l\'argent est bien arrivé.',
            style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}

// ----------------------------------------------------------------- Produits
class _ProductsTab extends StatefulWidget {
  const _ProductsTab();
  @override
  State<_ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<_ProductsTab> {
  late Future<List<PendingProduct>> _future;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _future = AdminService.pendingProducts();
  }

  void _reload() => setState(() => _future = AdminService.pendingProducts());

  Future<void> _decide(PendingProduct p, bool approve) async {
    String? reason;
    if (!approve) {
      reason = await _askReason(context, 'Refuser le produit');
      if (reason == null) return;
    }
    setState(() => _busyId = p.id);
    try {
      await AdminService.moderateProduct(p.id, approve ? 'approved' : 'rejected', reason: reason);
      if (mounted) _toast(context, approve ? 'Produit approuvé.' : 'Produit refusé.');
      _reload();
    } catch (e) {
      if (mounted) _toast(context, AdminService.friendly(e));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<PendingProduct>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return ListView(children: const [
              SizedBox(height: 60),
              EmptyState(icon: Icons.wifi_off, message: 'Chargement impossible. Tire vers le bas.'),
            ]);
          }
          final items = s.data ?? [];
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              if (items.isEmpty)
                const EmptyState(
                    icon: Icons.check_circle_outline, message: 'Aucun produit en attente.'),
              for (final p in items) _card(p),
            ],
          );
        },
      ),
    );
  }

  Widget _card(PendingProduct p) {
    final busy = _busyId == p.id;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Brand.cyan, width: 1.8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (p.coverUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
                height: 160,
                width: double.infinity,
                child: CachedNetworkImage(imageUrl: p.coverUrl!, fit: BoxFit.cover)),
          ),
        const SizedBox(height: 10),
        Text(p.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        Text(p.price == 0 ? 'Gratuit' : money(p.price, p.currency),
            style: const TextStyle(color: Brand.orange, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(p.description, maxLines: 4, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.redAccent)),
              onPressed: busy ? null : () => _decide(p, false),
              child: const Text('Refuser', style: TextStyle(color: Colors.redAccent)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
              onPressed: busy ? null : () => _decide(p, true),
              child: const Text('Approuver'),
            ),
          ),
        ]),
      ]),
    );
  }
}


// ------------------------------------------------------------------ Retraits
class _WithdrawalsTab extends StatefulWidget {
  const _WithdrawalsTab();
  @override
  State<_WithdrawalsTab> createState() => _WithdrawalsTabState();
}

class _WithdrawalsTabState extends State<_WithdrawalsTab> {
  late Future<List<PendingWithdrawal>> _future;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _future = AdminService.pendingWithdrawals();
  }

  void _reload() => setState(() => _future = AdminService.pendingWithdrawals());

  Future<void> _pay(PendingWithdrawal w) async {
    final ctrl = TextEditingController();
    final net = w.amount - w.fee;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Marquer comme payé'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Envoie ${money(net, w.currency)} à :\n${w.holder}\n${w.number} (${w.method == 'wave' ? 'Wave' : 'Orange Money'})',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          const Text('Puis confirme ici. Référence de ton transfert (facultatif) :'),
          TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'Ex : code de transaction')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('J\'ai envoyé')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = w.id);
    try {
      final ref = ctrl.text.trim();
      await AdminService.payWithdrawal(w.id, ref.isEmpty ? null : ref);
      if (mounted) _toast(context, 'Retrait marqué comme payé.');
      _reload();
    } catch (e) {
      if (mounted) _toast(context, AdminService.friendly(e));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _reject(PendingWithdrawal w) async {
    final reason = await _askReason(context, 'Refuser le retrait');
    if (reason == null) return;
    setState(() => _busyId = w.id);
    try {
      await AdminService.rejectWithdrawal(w.id, reason);
      if (mounted) _toast(context, 'Retrait refusé, solde rendu au vendeur.');
      _reload();
    } catch (e) {
      if (mounted) _toast(context, AdminService.friendly(e));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<PendingWithdrawal>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return ListView(children: const [
              SizedBox(height: 60),
              EmptyState(icon: Icons.wifi_off, message: 'Chargement impossible. Tire vers le bas.'),
            ]);
          }
          final items = s.data ?? [];
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              if (items.isEmpty)
                const EmptyState(
                    icon: Icons.check_circle_outline, message: 'Aucun retrait à traiter.'),
              for (final w in items) _card(w),
            ],
          );
        },
      ),
    );
  }

  Widget _card(PendingWithdrawal w) {
    final busy = _busyId == w.id;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Brand.orange, width: 1.8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('À envoyer : ${money(w.amount - w.fee, w.currency)}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Brand.orange)),
        Text('Demandé : ${money(w.amount, w.currency)} • frais ${money(w.fee, w.currency)}',
            style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        Text('Vendeur : ${w.seller}'),
        Text('Réseau : ${w.method == 'wave' ? 'Wave' : 'Orange Money'}'),
        Text('Titulaire : ${w.holder}'),
        Row(children: [
          Expanded(child: SelectableText('Numéro : ${w.number}')),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: w.number));
              _toast(context, 'Numéro copié.');
            },
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.redAccent)),
              onPressed: busy ? null : () => _reject(w),
              child: const Text('Refuser', style: TextStyle(color: Colors.redAccent)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
              onPressed: busy ? null : () => _pay(w),
              child: const Text('Payer'),
            ),
          ),
        ]),
      ]),
    );
  }
}


// --------------------------------------------------------------------- Avis
class _ReviewsTab extends StatefulWidget {
  const _ReviewsTab();
  @override
  State<_ReviewsTab> createState() => _ReviewsTabState();
}

class _ReviewsTabState extends State<_ReviewsTab> {
  late Future<List<ReportedReview>> _future;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _future = AdminService.reportedReviews();
  }

  void _reload() => setState(() => _future = AdminService.reportedReviews());

  Future<void> _act(ReportedReview r, bool hide) async {
    setState(() => _busyId = r.reviewId);
    try {
      if (hide) {
        await AdminService.hideReview(r.reviewId);
      } else {
        await AdminService.keepReview(r.reviewId);
      }
      if (mounted) _toast(context, hide ? 'Avis masqué.' : 'Avis conservé.');
      _reload();
    } catch (e) {
      if (mounted) _toast(context, AdminService.friendly(e));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<ReportedReview>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return ListView(children: const [
              SizedBox(height: 60),
              EmptyState(icon: Icons.wifi_off, message: 'Chargement impossible. Tire vers le bas.'),
            ]);
          }
          final items = s.data ?? [];
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              if (items.isEmpty)
                const EmptyState(
                    icon: Icons.check_circle_outline, message: 'Aucun avis signalé.'),
              for (final r in items) _card(r),
            ],
          );
        },
      ),
    );
  }

  Widget _card(ReportedReview r) {
    final busy = _busyId == r.reviewId;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.redAccent, width: 1.8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.product, style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('${r.author} • ${'★' * r.rating}${'☆' * (5 - r.rating)}'),
        if (r.comment != null) ...[
          const SizedBox(height: 6),
          Text(r.comment!),
        ],
        const SizedBox(height: 8),
        Text('Signalé ${r.reasons.length} fois : ${r.reasons.toSet().join(', ')}',
            style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: busy ? null : () => _act(r, false),
              child: const Text('Conserver'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: busy ? null : () => _act(r, true),
              child: const Text('Masquer'),
            ),
          ),
        ]),
      ]),
    );
  }
}


// ------------------------------------------------------------------ Support
class _SupportTab extends StatefulWidget {
  const _SupportTab();
  @override
  State<_SupportTab> createState() => _SupportTabState();
}

class _SupportTabState extends State<_SupportTab> {
  late Future<List<Ticket>> _future;

  @override
  void initState() {
    super.initState();
    _future = SupportService.openTickets();
  }

  void _reload() => setState(() => _future = SupportService.openTickets());

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<Ticket>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return ListView(children: const [
              SizedBox(height: 60),
              EmptyState(icon: Icons.wifi_off, message: 'Chargement impossible. Tire vers le bas.'),
            ]);
          }
          final items = s.data ?? [];
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              if (items.isEmpty)
                const EmptyState(icon: Icons.check_circle_outline, message: 'Aucun ticket ouvert.'),
              for (final t in items)
                GestureDetector(
                  onTap: () async {
                    await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => TicketThreadScreen(ticket: t, staff: true)));
                    _reload();
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: t.status == 'open' ? Brand.yellow : Brand.cyan, width: 1.6),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.subject, style: const TextStyle(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 2),
                      Text('${SupportService.categories[t.category] ?? t.category} • ${SupportService.statusLabel(t.status)}',
                          style: const TextStyle(fontSize: 12)),
                      if (t.author != null) Text(t.author!, style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}


// ---------------------------------------------------------------- Commandes
class _OrdersTab extends StatefulWidget {
  const _OrdersTab();
  @override
  State<_OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<_OrdersTab> {
  late Future<List<PaidOrder>> _future;

  @override
  void initState() {
    super.initState();
    _future = AdminService.paidOrders();
  }

  void _reload() => setState(() => _future = AdminService.paidOrders());

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _refund(PaidOrder o) async {
    final reason = TextEditingController();
    final ref = TextEditingController();
    bool revoke = true;
    bool recover = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: const Text('Rembourser la commande'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Envoie d\'abord ${money(o.total, o.currency)} à l\'acheteur par ${o.method == 'wave' ? 'Wave' : 'Orange Money'}'
                  '${o.txCode != null ? ' (retrouve son numéro grâce au code ${o.txCode})' : ''}, puis enregistre le remboursement ici.',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              TextField(controller: reason, decoration: const InputDecoration(labelText: 'Motif (visible par l\'acheteur)')),
              TextField(controller: ref, decoration: const InputDecoration(labelText: 'Référence du remboursement (facultatif)')),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Retirer l\'accès au produit'),
                value: revoke,
                onChanged: (v) => setS(() => revoke = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Déduire du solde du vendeur'),
                subtitle: const Text('Sinon, la plateforme absorbe la part du vendeur.'),
                value: recover,
                onChanged: (v) => setS(() => recover = v),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () {
                if (reason.text.trim().length >= 3) Navigator.pop(context, true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await AdminService.refundOrder(o.id,
          reason: reason.text.trim(),
          reference: ref.text.trim().isEmpty ? null : ref.text.trim(),
          revokeAccess: revoke,
          recoverFromSeller: recover);
      if (mounted) _toast(context, 'Remboursement enregistré.');
      _reload();
    } catch (e) {
      if (mounted) _toast(context, AdminService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<PaidOrder>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return ListView(children: const [
              SizedBox(height: 60),
              EmptyState(icon: Icons.wifi_off, message: 'Chargement impossible. Tire vers le bas.'),
            ]);
          }
          final items = s.data ?? [];
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              if (items.isEmpty)
                const EmptyState(icon: Icons.receipt_long, message: 'Aucune commande payée.'),
              for (final o in items)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Brand.cyan, width: 1.6),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(money(o.total, o.currency),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Brand.orange)),
                    Text(o.products.isEmpty ? 'Commande' : o.products.join(', '),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${o.buyer} • ${_date(o.paidAt)}', style: const TextStyle(fontSize: 12)),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _refund(o),
                        icon: const Icon(Icons.undo, color: Colors.redAccent),
                        label: const Text('Rembourser', style: TextStyle(color: Colors.redAccent)),
                      ),
                    ),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}
