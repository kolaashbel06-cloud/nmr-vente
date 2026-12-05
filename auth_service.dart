import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;
import 'push_service.dart';

final _client = Supabase.instance.client;

/// Toute la logique de compte (connexion, profil, vendeur) est ici.
class AuthService {
  static User? get user => _client.auth.currentUser;
  static Stream<AuthState> get changes => _client.auth.onAuthStateChange;

  static Future<void> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(email: email.trim(), password: password);
  }

  /// Connexion avec Google : ouvre le navigateur, puis l'app est rouverte par lien profond.
  static Future<void> signInWithGoogle() async {
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'com.nmrvente.nmr_vente://login-callback',
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  /// Retourne true si la session est ouverte tout de suite,
  /// false si une vérification par e-mail est nécessaire.
  static Future<bool> signUp({
    required String email,
    required String password,
    required String displayName,
    required String username,
  }) async {
    final res = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'display_name': displayName.trim(),
        'username': username.trim().toLowerCase(),
      },
    );
    return res.session != null;
  }

  static Future<void> signOut() async {
    await PushService.unregister();
    await _client.auth.signOut();
  }

  static Future<Map<String, dynamic>?> myProfile() =>
      _client.from('profiles').select().eq('id', user!.id).maybeSingle();

  static Future<Map<String, dynamic>?> mySeller() =>
      _client.from('seller_profiles').select().eq('user_id', user!.id).maybeSingle();

  static Future<List<String>> myRoles() async {
    if (user == null) return [];
    final rows = await _client.from('user_roles').select('role').eq('user_id', user!.id);
    return rows.map<String>((r) => r['role'] as String).toList();
  }

  static Future<void> becomeSeller(String shop, String bio) async {
    await _client.rpc('become_seller',
        params: {'p_shop_name': shop.trim(), 'p_bio': bio.trim()});
  }

  static String friendly(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('invalid login')) return 'E-mail ou mot de passe incorrect.';
    if (m.contains('not confirmed')) {
      return 'Confirme d\'abord ton e-mail (regarde ta boîte de réception).';
    }
    if (m.contains('already registered') || m.contains('already been registered')) {
      return 'Un compte existe déjà avec cet e-mail.';
    }
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'Trop de tentatives. Réessaie dans quelques minutes.';
    }
    if (m.contains('database error')) {
      return 'Ce pseudo est déjà pris. Choisis-en un autre.';
    }
    if (m.contains('password')) return 'Mot de passe trop faible (8 caractères minimum).';
    if (m.contains('socket') || m.contains('network') || m.contains('host')) {
      return 'Pas de connexion Internet.';
    }
    return 'Une erreur est survenue. Réessaie.';
  }
}
