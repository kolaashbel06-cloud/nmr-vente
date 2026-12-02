import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/auth_service.dart';
import 'auth_screen.dart';

/// Retourne true si l'utilisateur est (ou devient) connecté.
Future<bool> requireLogin(BuildContext context) async {
  if (AuthService.user != null) return true;
  final ok = await Navigator.push<bool>(
      context, MaterialPageRoute(builder: (_) => const _LoginGate()));
  return ok == true;
}

class _LoginGate extends StatefulWidget {
  const _LoginGate();
  @override
  State<_LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends State<_LoginGate> {
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = AuthService.changes.listen((s) {
      if (s.session != null && mounted) Navigator.pop(context, true);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Connexion requise',
              style: TextStyle(fontWeight: FontWeight.w900)),
          backgroundColor: Colors.transparent,
        ),
        body: const SafeArea(child: AuthScreen()),
      );
}
