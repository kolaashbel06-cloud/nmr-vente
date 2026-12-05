import 'package:flutter/material.dart';
import '../data/wallet_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late Future<List<dynamic>> _future;

  Future<List<dynamic>> _load() => Future.wait<dynamic>([
        WalletService.balance(),
        WalletService.rules(),
        WalletService.sales(),
        WalletService.withdrawals(),
      ]);

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  void _reload() => setState(() => _future = _load());

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  Future<void> _openWithdraw(WalletBalance b, WalletRules r) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _WithdrawSheet(balance: b, rules: r),
    );
    if (ok == true && mounted) {
      _toast('Demande envoyée. Tu seras notifié quand elle sera traitée.');
      _reload();
    }
  }

  Future<void> _cancel(WithdrawalLine w) async {
    try {
      await WalletService.cancel(w.id);
      if (mounted) _toast('Demande annulée.');
      _reload();
    } catch (e) {
      if (mounted) _toast(WalletService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Portefeuille', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await _future;
        },
        child: FutureBuilder<List<dynamic>>(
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
            final b = s.data![0] as WalletBalance;
            final r = s.data![1] as WalletRules;
            final sales = s.data![2] as List<SaleLine>;
            final wds = s.data![3] as List<WithdrawalLine>;
            final canWithdraw = b.available >= r.minAmount && b.available > r.fee;
            final hasOpen = wds.any((w) => w.status == 'pending');
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                      gradient: Brand.hero, borderRadius: BorderRadius.circular(26)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Solde disponible',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(money(b.available, 'XOF'),
                        style: const TextStyle(
                            color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
                  ]),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  _stat('En attente', b.pending, Brand.yellow),
                  const SizedBox(width: 10),
                  _stat('Bloqué', b.blocked, Brand.orange),
                  const SizedBox(width: 10),
                  _stat('Retiré', b.withdrawn, Brand.cyan),
                ]),
                const SizedBox(height: 10),
                Text(
                    '${r.holdDays == 0 ? 'Une vente est disponible immédiatement après le paiement. ' : 'Une vente devient disponible ${r.holdDays} jour${r.holdDays > 1 ? 's' : ''} après le paiement. '}'
                    'Retrait minimum : ${money(r.minAmount, 'XOF')}'
                    '${r.fee > 0 ? ' • Frais : ${money(r.fee, 'XOF')}' : ''}.',
                    style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 14),
                SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.magenta,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: (canWithdraw && !hasOpen) ? () => _openWithdraw(b, r) : null,
                    icon: const Icon(Icons.account_balance_wallet),
                    label: Text(
                        hasOpen ? 'Demande en cours' : 'Demander un retrait',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  ),
                ),
                const SizedBox(height: 26),
                const SectionTitle('Mes retraits', Brand.cyan),
                const SizedBox(height: 12),
                if (wds.isEmpty)
                  const EmptyState(icon: Icons.savings_outlined, message: 'Aucun retrait pour le moment.'),
                for (final w in wds) _withdrawalCard(w),
                const SizedBox(height: 26),
                const SectionTitle('Mes ventes', Brand.magenta),
                const SizedBox(height: 12),
                if (sales.isEmpty)
                  const EmptyState(icon: Icons.sell_outlined, message: 'Aucune vente pour le moment.'),
                for (final l in sales) _saleCard(l),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stat(String label, num value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: color.withAlpha(35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color, width: 1.8),
          ),
          child: Column(children: [
            Text(money(value, 'XOF'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  Widget _withdrawalCard(WithdrawalLine w) {
    String label;
    Color color;
    switch (w.status) {
      case 'paid':
        label = 'Payé';
        color = Brand.cyan;
        break;
      case 'rejected':
        label = 'Refusé';
        color = Colors.redAccent;
        break;
      case 'cancelled':
        label = 'Annulé';
        color = Colors.grey;
        break;
      default:
        label = 'En attente';
        color = Brand.yellow;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color, width: 1.6),
        color: color.withAlpha(25),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(money(w.amount, w.currency),
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17))),
          Text(label, style: TextStyle(fontWeight: FontWeight.w900, color: color)),
        ]),
        const SizedBox(height: 4),
        Text('${w.method == 'wave' ? 'Wave' : 'Orange Money'} • ${_date(w.createdAt)}'
            '${w.fee > 0 ? ' • Reçu : ${money(w.amount - w.fee, w.currency)}' : ''}',
            style: const TextStyle(fontSize: 12)),
        if (w.note != null && w.status != 'paid') Text('Motif : ${w.note}', style: const TextStyle(fontSize: 12)),
        if (w.note != null && w.status == 'paid') Text('Référence : ${w.note}', style: const TextStyle(fontSize: 12)),
        if (w.status == 'pending')
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => _cancel(w), child: const Text('Annuler la demande')),
          ),
      ]),
    );
  }

  Widget _saleCard(SaleLine l) {
    final released = l.releasedAt != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Brand.magenta.withAlpha(110), width: 1.4),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.title, style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Vendu ${money(l.unitPrice, l.currency)} • commission ${l.commissionPercent}% (${money(l.commissionAmount, l.currency)})',
            style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Row(children: [
          Text('Pour toi : ${money(l.sellerAmount, l.currency)}',
              style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.orange)),
          const Spacer(),
          Text(released ? 'Disponible' : 'En attente',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: released ? Brand.cyan : Brand.yellow)),
        ]),
        Text(_date(l.paidAt), style: const TextStyle(fontSize: 11)),
      ]),
    );
  }
}

class _WithdrawSheet extends StatefulWidget {
  const _WithdrawSheet({required this.balance, required this.rules});
  final WalletBalance balance;
  final WalletRules rules;
  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _amount;
  final _number = TextEditingController();
  final _holder = TextEditingController();
  final _password = TextEditingController();
  String _method = 'orange_money';
  bool _busy = false;
  bool _hide = true;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: widget.balance.available.round().toString());
  }

  @override
  void dispose() {
    _amount.dispose();
    _number.dispose();
    _holder.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await WalletService.verifyPassword(_password.text);
      await WalletService.requestWithdrawal(
        amount: int.parse(_amount.text.trim()),
        method: _method,
        number: _number.text,
        holder: _holder.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(WalletService.friendly(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = int.tryParse(_amount.text.trim()) ?? 0;
    final net = amount - widget.rules.fee;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Demander un retrait',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            TextFormField(
              controller: _amount,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'Montant (FCFA)', border: OutlineInputBorder()),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null) return 'Nombre entier';
                if (n < widget.rules.minAmount) {
                  return 'Minimum ${widget.rules.minAmount.round()} FCFA';
                }
                if (n > widget.balance.available) return 'Dépasse ton solde disponible';
                if (n <= widget.rules.fee) return 'Doit dépasser les frais';
                return null;
              },
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                  'Frais : ${money(widget.rules.fee, 'XOF')} • Tu recevras : ${money(net < 0 ? 0 : net, 'XOF')}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'orange_money', label: Text('Orange Money')),
                ButtonSegment(value: 'wave', label: Text('Wave')),
              ],
              selected: {_method},
              onSelectionChanged: (s) => setState(() => _method = s.first),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _number,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                  labelText: 'Numéro qui reçoit', border: OutlineInputBorder()),
              validator: (v) => RegExp(r'^[0-9+ ]{8,16}$').hasMatch((v ?? '').trim())
                  ? null
                  : 'Numéro invalide',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _holder,
              decoration: const InputDecoration(
                  labelText: 'Nom du titulaire', border: OutlineInputBorder()),
              validator: (v) => (v ?? '').trim().length < 3 ? 'Nom requis' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: _hide,
              decoration: InputDecoration(
                labelText: 'Ton mot de passe (sécurité)',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
              validator: (v) => (v ?? '').isEmpty ? 'Requis' : null,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
                onPressed: _busy ? null : _send,
                child: _busy
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Envoyer la demande',
                        style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
