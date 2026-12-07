import 'package:supabase_flutter/supabase_flutter.dart';

final _c = Supabase.instance.client;

class Ticket {
  Ticket({
    required this.id,
    required this.category,
    required this.subject,
    required this.status,
    required this.updatedAt,
    this.author,
  });
  final String id;
  final String category;
  final String subject;
  final String status;
  final DateTime updatedAt;
  final String? author;
}

class TicketMessage {
  TicketMessage({required this.id, required this.body, required this.isStaff, required this.createdAt});
  final String id;
  final String body;
  final bool isStaff;
  final DateTime createdAt;
}

class SupportService {
  static const categories = <String, String>{
    'paiement': 'Paiement',
    'telechargement': 'Téléchargement',
    'compte': 'Compte',
    'produit': 'Produit',
    'vendeur': 'Vendeur',
    'remboursement': 'Remboursement',
    'droits_auteur': 'Droits d\'auteur',
    'autre': 'Autre problème',
  };

  static String statusLabel(String s) {
    switch (s) {
      case 'answered':
        return 'Réponse reçue';
      case 'closed':
        return 'Fermé';
      default:
        return 'Ouvert';
    }
  }

  static List<Ticket> _parse(List rows, {bool withAuthor = false}) {
    return rows.map<Ticket>((raw) {
      final r = Map<String, dynamic>.from(raw as Map);
      String? author;
      if (withAuthor) {
        final p = r['profiles'] as Map<String, dynamic>?;
        final name = (p?['display_name'] as String?) ?? 'Utilisateur';
        final user = p?['username'] as String?;
        author = user == null ? name : '$name (@$user)';
      }
      return Ticket(
        id: r['id'] as String,
        category: r['category'] as String,
        subject: r['subject'] as String,
        status: r['status'] as String,
        updatedAt: DateTime.parse(r['updated_at'] as String).toLocal(),
        author: author,
      );
    }).toList();
  }

  static Future<List<Ticket>> myTickets() async {
    final rows = await _c
        .from('support_tickets')
        .select('id,category,subject,status,updated_at')
        .eq('user_id', _c.auth.currentUser!.id)
        .order('updated_at', ascending: false);
    return _parse(rows);
  }

  /// Pour l'équipe support : tickets non fermés.
  static Future<List<Ticket>> openTickets() async {
    final rows = await _c
        .from('support_tickets')
        .select('id,category,subject,status,updated_at,profiles(display_name,username)')
        .neq('status', 'closed')
        .order('updated_at', ascending: true);
    return _parse(rows, withAuthor: true);
  }

  static Future<List<TicketMessage>> messages(String ticketId) async {
    final rows = await _c
        .from('support_messages')
        .select('id,body,is_staff,created_at')
        .eq('ticket_id', ticketId)
        .order('created_at', ascending: true);
    return rows
        .map<TicketMessage>((r) => TicketMessage(
              id: r['id'] as String,
              body: r['body'] as String,
              isStaff: r['is_staff'] as bool,
              createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
            ))
        .toList();
  }

  static Future<String> create(String category, String subject, String message) async {
    final r = await _c.rpc('create_ticket',
        params: {'p_category': category, 'p_subject': subject, 'p_message': message});
    return r as String;
  }

  static Future<void> reply(String ticketId, String body) async {
    await _c.rpc('add_support_message', params: {'p_ticket_id': ticketId, 'p_body': body});
  }

  static Future<void> close(String ticketId) async {
    await _c.rpc('close_ticket', params: {'p_ticket_id': ticketId});
  }

  static String friendly(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('trop de tickets')) {
      return 'Tu as déjà 5 tickets ouverts. Ferme-en un avant d\'en créer un nouveau.';
    }
    if (m.contains('sujet invalide')) return 'Le sujet doit faire entre 3 et 120 caractères.';
    if (m.contains('message invalide')) return 'Le message doit faire entre 5 et 2000 caractères.';
    if (m.contains('accès refusé')) return 'Action non autorisée.';
    if (m.contains('socket') || m.contains('network') || m.contains('host')) {
      return 'Pas de connexion Internet.';
    }
    return 'Une erreur est survenue. Réessaie.';
  }
}
