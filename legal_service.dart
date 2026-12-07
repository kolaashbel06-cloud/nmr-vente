import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

final _c = Supabase.instance.client;

/// Pages légales hébergées sur le site public (adresse réglée dans Supabase, sans mise à jour de l'app).
class LegalService {
  static const docs = <String, String>{
    'conditions.html': 'Conditions d\'utilisation',
    'confidentialite.html': 'Politique de confidentialité',
    'regles-vendeurs.html': 'Règles vendeurs',
    'remboursement.html': 'Politique de remboursement',
    'licences.html': 'Licences d\'utilisation',
    'faq.html': 'FAQ',
  };

  /// Retourne false si le site n'est pas encore configuré ou ne peut pas s'ouvrir.
  static Future<bool> open(String file) async {
    try {
      final r = Map<String, dynamic>.from(await _c.rpc('get_public_settings') as Map);
      final base = r['site_url'] as String?;
      if (base == null || base.isEmpty) return false;
      final url = base.endsWith('/') ? '$base$file' : '$base/$file';
      return await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
