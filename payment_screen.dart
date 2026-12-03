import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/product_service.dart';
import '../data/seller_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.orderId,
    required this.amount,
    required this.currency,
    required this.title,
  });
  final String orderId;
  final num amount;
  final String currency;
  final String title;
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late Future<Map<String, dynamic>> _info;
  String _method = 'orange_money';
  final _code = TextEditingController();
  PlatformFile? _proof;
  bool _busy = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _info = ProductService.paymentInfo();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _toast('Copié !');
  }

  Future<void> _pickProof() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image);
    final f = r?.files.single;
    if (f == null || f.path == null) return;
    if (!SellerService.imageMime.containsKey(SellerService.ext(f.name))) {
      _toast('Image JPG, PNG ou WEBP uniquement.');
      return;
    }
    if (f.size > SellerService.maxPreviewBytes) {
      _toast('Image trop lourde (5 Mo maximum).');
      return;
    }
    setState(() => _proof = f);
  }

  Future<void> _submit() async {
    final isOrange = _method == 'orange_money';
    if (isOrange && !RegExp(r'^[A-Za-z0-9._-]{6,40}$').hasMatch(_code.text.trim())) {
      _toast('Code invalide. Saisis le code de transaction reçu par SMS (pas le code USSD).');
      return;
    }
    if (!isOrange && _proof == null) {
      _toast('Ajoute la capture d\'écran de ton reçu Wave.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ProductService.submitManualPayment(
        orderId: widget.orderId,
        method: _method,
        txCode: isOrange ? _code.text : null,
        proof: isOrange ? null : File(_proof!.path!),
        proofExt: isOrange ? null : SellerService.ext(_proof!.name),
      );
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast(ProductService.friendly(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _success();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paiement', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _info,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return const Center(
                child: EmptyState(
                    icon: Icons.wifi_off, message: 'Impossible de charger les moyens de paiement.'));
          }
          final info = Map<String, dynamic>.from(s.data![_method == 'wave' ? 'wave' : 'orange'] as Map);
          return AbsorbPointer(
            absorbing: _busy,
            child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 40), children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    gradient: Brand.hero, borderRadius: BorderRadius.circular(24)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(money(widget.amount, widget.currency),
                      style: const TextStyle(
                          color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
                ]),
              ),
              const SizedBox(height: 22),
              const SectionTitle('Choisis le réseau', Brand.cyan),
              const SizedBox(height: 12),
              Row(children: [
                _methodTile('orange_money', 'Orange Money', Brand.orange),
                const SizedBox(width: 12),
                _methodTile('wave', 'Wave', Brand.cyan),
              ]),
              const SizedBox(height: 22),
              if (info['number'] == null)
                const EmptyState(
                    icon: Icons.construction,
                    message: 'Ce moyen de paiement n\'est pas encore disponible. Essaie l\'autre réseau.')
              else
                ..._instructions(info),
            ]),
          );
        },
      ),
    );
  }

  Widget _methodTile(String id, String label, Color color) {
    final sel = _method == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _method = id),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: sel ? color.withAlpha(50) : null,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: sel ? color : Colors.grey, width: sel ? 2.4 : 1.2),
          ),
          child: Center(
              child: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
        ),
      ),
    );
  }

  Widget _copyBox(String text) => Container(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Brand.violet, width: 1.6),
        ),
        child: Row(children: [
          Expanded(
              child: SelectableText(text,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w900, color: Brand.cyan))),
          IconButton(icon: const Icon(Icons.copy, color: Brand.magenta), onPressed: () => _copy(text)),
        ]),
      );

  List<Widget> _instructions(Map<String, dynamic> info) {
    final number = info['number'] as String;
    final name = info['name'] as String?;
    final amount = widget.amount.round().toString();
    final isOrange = _method == 'orange_money';
    final ussd = (info['ussd'] as String? ?? '')
        .replaceAll('{number}', number)
        .replaceAll('{amount}', amount);

    return [
      if (name != null)
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Destinataire', style: TextStyle(fontWeight: FontWeight.w700)),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
        ]),
      const SizedBox(height: 14),
      if (isOrange) ...[
        const Text('1. Compose ce code USSD', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        _copyBox(ussd),
        const SizedBox(height: 16),
        const Text('2. Saisis le code de transaction reçu par SMS',
            style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        TextField(
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: 'Ex : MP2405.123.A456',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ] else ...[
        Text('1. Envoie $amount FCFA à ce numéro Wave',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        _copyBox(number),
        const SizedBox(height: 16),
        const Text('2. Ajoute la capture d\'écran du reçu',
            style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        InkWell(
          onTap: _pickProof,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: _proof == null ? 90 : 200,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Brand.cyan, width: 1.6),
            ),
            child: _proof == null
                ? const Center(child: Text('Touche pour ajouter le reçu'))
                : ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.file(File(_proof!.path!), fit: BoxFit.contain)),
          ),
        ),
      ],
      const SizedBox(height: 24),
      SizedBox(
        height: 54,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Brand.magenta,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const CircularProgressIndicator(color: Colors.white)
              : const Text('Confirmer mon paiement',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        ),
      ),
      const SizedBox(height: 10),
      const Text(
        'Ton paiement sera vérifié avant la livraison du fichier. Ne mens pas sur le code : les paiements non retrouvés sont refusés.',
        style: TextStyle(fontSize: 12),
      ),
    ];
  }

  Widget _success() => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              ShaderMask(
                shaderCallback: (r) => Brand.hero.createShader(r),
                child: const Icon(Icons.check_circle, size: 110, color: Colors.white),
              ),
              const SizedBox(height: 18),
              const Text('Paiement envoyé !',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              const Text(
                'Nous vérifions ton paiement. Ton produit sera disponible dans ta bibliothèque dès sa confirmation.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 26),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Retour à l\'accueil',
                    style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ]),
          ),
        ),
      );
}
