import 'package:flutter/material.dart';
import '../data/support_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Conversation d'un ticket (utilisée par le client et par l'équipe support).
class TicketThreadScreen extends StatefulWidget {
  const TicketThreadScreen({super.key, required this.ticket, this.staff = false});
  final Ticket ticket;
  final bool staff;
  @override
  State<TicketThreadScreen> createState() => _TicketThreadScreenState();
}

class _TicketThreadScreenState extends State<TicketThreadScreen> {
  late Future<List<TicketMessage>> _future;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;
  late String _status;

  @override
  void initState() {
    super.initState();
    _status = widget.ticket.status;
    _future = SupportService.messages(widget.ticket.id);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    try {
      await SupportService.reply(widget.ticket.id, text);
      _input.clear();
      setState(() {
        _status = widget.staff ? 'answered' : 'open';
        _future = SupportService.messages(widget.ticket.id);
      });
    } catch (e) {
      if (mounted) _toast(SupportService.friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() async {
    try {
      await SupportService.close(widget.ticket.id);
      if (mounted) {
        setState(() => _status = 'closed');
        _toast('Ticket fermé.');
      }
    } catch (e) {
      if (mounted) _toast(SupportService.friendly(e));
    }
  }

  String _time(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final closed = _status == 'closed';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.ticket.subject,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
        actions: [
          if (!closed)
            TextButton(onPressed: _close, child: const Text('Fermer')),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Row(children: [
            Text('${SupportService.categories[widget.ticket.category] ?? widget.ticket.category} • ${SupportService.statusLabel(_status)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            if (widget.ticket.author != null) ...[
              const Spacer(),
              Text(widget.ticket.author!, style: const TextStyle(fontSize: 12)),
            ],
          ]),
        ),
        Expanded(
          child: FutureBuilder<List<TicketMessage>>(
            future: _future,
            builder: (c, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (s.hasError) {
                return const Center(
                    child: EmptyState(icon: Icons.wifi_off, message: 'Chargement impossible.'));
              }
              final msgs = s.data ?? [];
              return ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                itemCount: msgs.length,
                itemBuilder: (_, i) {
                  final m = msgs[i];
                  // Du point de vue de l'équipe, le « côté droit » est le support.
                  final mine = widget.staff ? m.isStaff : !m.isStaff;
                  final color = m.isStaff ? Brand.cyan : Brand.magenta;
                  return Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: color.withAlpha(mine ? 60 : 30),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: color, width: 1.4),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m.isStaff ? 'Support NMR VENTE' : (widget.staff ? 'Client' : 'Moi'),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 3),
                        Text(m.body),
                        const SizedBox(height: 4),
                        Text(_time(m.createdAt), style: const TextStyle(fontSize: 10)),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: closed
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Ce ticket est fermé. Écris un message pour le rouvrir.',
                        style: TextStyle(fontSize: 12)))
                : const SizedBox.shrink(),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Ton message…',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Brand.magenta),
                onPressed: _busy ? null : _send,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Icon(Icons.send, color: Colors.white),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
