import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'seller_service.dart';

final _c = Supabase.instance.client;

/// Modification du profil et suppression du compte.
class AccountService {
  static String get _uid => _c.auth.currentUser!.id;

  static Future<void> updateProfile({
    required String displayName,
    required String username,
    String? country,
    required String language,
  }) async {
    final c = (country ?? '').trim();
    await _c.from('profiles').update({
      'display_name': displayName.trim(),
      'username': username.trim().toLowerCase(),
      'country': c.isEmpty ? null : c,
      'language': language,
    }).eq('id', _uid);
  }

  static Future<String> uploadAvatar(File file, String ext) async {
    final path = '$_uid/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _c.storage.from('avatars').upload(path, file,
        fileOptions: FileOptions(contentType: SellerService.imageMime[ext]!));
    final url = _c.storage.from('avatars').getPublicUrl(path);
    await _c.from('profiles').update({'avatar_url': url}).eq('id', _uid);
    return url;
  }

  /// Anonymise le compte (l'historique financier est conservé) puis ferme la session.
  static Future<void> deleteAccount() async {
    await _c.rpc('delete_my_account');
    try {
      await _c.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  }

  static String friendly(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('duplicate') || m.contains('unique')) return 'Ce pseudo est déjà pris.';
    if (m.contains('check') || m.contains('violates')) {
      return 'Pseudo invalide : 3 à 20 caractères (lettres minuscules, chiffres, _).';
    }
    if (m.contains('solde à retirer')) {
      return 'Retire d\'abord ton solde (portefeuille) avant de supprimer ton compte.';
    }
    if (m.contains('retrait en cours')) return 'Un retrait est en cours : attends qu\'il soit traité.';
    if (m.contains('paiement en cours')) return 'Un paiement est en cours de vérification : attends sa validation.';
    if (m.contains('compte administrateur')) {
      return 'Un compte administrateur ne peut pas être supprimé directement.';
    }
    if (m.contains('socket') || m.contains('network') || m.contains('host')) {
      return 'Pas de connexion Internet.';
    }
    return 'Une erreur est survenue. Réessaie.';
  }
}
