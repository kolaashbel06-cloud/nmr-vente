import 'package:flutter/material.dart';
import '../data/support_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'ticket_thread_screen.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  late Future<List<Ticket>> _future;

  @override
  void initState() {
    super.initState();
    _future = SupportService.myTickets();
  }

  void _reload() => setState(() => _future = SupportService.myTickets());

  Future<void> _new() async {
    final t = await showModalBottomSheet<Ticket>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _NewTicketSheet(),
    );
    if (t != null && mounted) {
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => TicketThreadScreen(ticket: t)));
      _reload();
    }
  }

  Color _color(String s) {
    switch (s) {
      case 'answered':
        return Brand.cyan;
      case 'closed':
        return Colors.grey;
      default:
        return Brand.yellow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aide et support', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.magenta,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_comment),
        label: const Text('Nouveau ticket', style: TextStyle(fontWeight: FontWeight.w900)),
        onPressed: _new,
      ),
      body: RefreshIndicator(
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
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 100),
              children: [
                if (items.isEmpty)
                  const EmptyState(
                      icon: Icons.support_agent,
                      message: 'Aucun ticket. Une question ? Un problème ? Écris-nous !'),
                for (final t in items)
                  GestureDetector(
                    onTap: () async {
                      await Navigator.push(context,
                          MaterialPageRoute(builder: (_) => TicketThreadScreen(ticket: t)));
                      _reload();
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _color(t.status), width: 1.6),
                      ),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(t.subject, style: const TextStyle(fontWeight: FontWeight.w900)),
                            const SizedBox(height: 2),
                            Text(SupportService.categories[t.category] ?? t.category,
                                style: const TextStyle(fontSize: 12)),
                          ]),
                        ),
                        Text(SupportService.statusLabel(t.status),
                            style: TextStyle(fontWeight: FontWeight.w800, color: _color(t.status), fontSize: 12)),
                      ]),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NewTicketSheet extends StatefulWidget {
  const _NewTicketSheet();
  @override
  State<_NewTicketSheet> createState() => _NewTicketSheetState();
}

class _NewTicketSheetState extends State<_NewTicketSheet> {
  final _form = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  String _category = 'autre';
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final id = await SupportService.create(_category, _subject.text, _message.text);
      if (mounted) {
        Navigator.pop(
            context,
            Ticket(
                id: id,
                category: _category,
                subject: _subject.text.trim(),
                status: 'open',
                updatedAt: DateTime.now()));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(SupportService.friendly(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(22, 0, 22, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Nouveau ticket',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(labelText: 'Catégorie', border: OutlineInputBorder()),
                items: [
                  for (final e in SupportService.categories.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _category = v ?? 'autre'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _subject,
                decoration: const InputDecoration(labelText: 'Sujet', border: OutlineInputBorder()),
                validator: (v) => (v ?? '').trim().length < 3 ? '3 caractères minimum' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _message,
                maxLines: 5,
                maxLength: 2000,
                decoration: const InputDecoration(
                    labelText: 'Explique ton problème', border: OutlineInputBorder()),
                validator: (v) => (v ?? '').trim().length < 5 ? '5 caractères minimum' : null,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
                  onPressed: _busy ? null : _send,
                  child: _busy
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Envoyer', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ]),
          ),
        ),
      );
}
