import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _c = Supabase.instance.client;

/// Notifications push (Firebase Cloud Messaging, utilisé uniquement pour la livraison).
/// Si Firebase n'est pas configuré, l'application fonctionne normalement sans push.
class PushService {
  static bool _started = false;
  static bool _ready = false;
  static String? _token;

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await Firebase.initializeApp();
      _ready = true;
    } catch (_) {
      return;
    }
    _c.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.signedIn) _register();
    });
    FirebaseMessaging.instance.onTokenRefresh.listen((t) {
      _token = t;
      _send(t);
    });
    if (_c.auth.currentUser != null) await _register();
  }

  static Future<void> _register() async {
    if (!_ready) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final t = await FirebaseMessaging.instance.getToken();
      if (t == null) return;
      _token = t;
      await _send(t);
    } catch (_) {}
  }

  static Future<void> _send(String token) async {
    if (_c.auth.currentUser == null) return;
    try {
      await _c.rpc('register_device_token', params: {'p_token': token, 'p_platform': 'android'});
    } catch (_) {}
  }

  /// À appeler avant la déconnexion : cet appareil ne recevra plus les notifications du compte.
  static Future<void> unregister() async {
    final t = _token;
    if (t == null) return;
    try {
      await _c.rpc('unregister_device_token', params: {'p_token': t});
    } catch (_) {}
  }
}
