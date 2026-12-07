import 'package:flutter/material.dart';
import '../data/auth_service.dart';
import '../data/legal_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _name = TextEditingController();
  final _user = TextEditingController();
  bool _register = false;
  bool _accept = false;
  bool _hide = true;
  bool _busy = false;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _pass2.dispose();
    _name.dispose();
    _user.dispose();
    super.dispose();
  }

  void _toast(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_register && !_accept) {
      _toast('Accepte les conditions d\'utilisation pour continuer.');
      return;
    }
    setState(() {
      _busy = true;
      _info = null;
    });
    try {
      if (_register) {
        final loggedIn = await AuthService.signUp(
          email: _email.text,
          password: _pass.text,
          displayName: _name.text,
          username: _user.text,
        );
        if (!loggedIn && mounted) {
          setState(() {
            _register = false;
            _info = 'Compte créé ! Un e-mail de vérification vient de t\'être envoyé. '
                'Confirme-le puis connecte-toi.';
          });
        }
      } else {
        await AuthService.signIn(_email.text, _pass.text);
      }
    } catch (e) {
      if (mounted) _toast(AuthService.friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    try {
      await AuthService.signInWithGoogle();
    } catch (e) {
      if (mounted) _toast(AuthService.friendly(e));
    }
  }

  InputDecoration _dec(String label, IconData icon, {Widget? suffix}) {
    OutlineInputBorder b(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: c, width: w));
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Brand.magenta),
      suffixIcon: suffix,
      enabledBorder: b(Brand.violet, 1.6),
      focusedBorder: b(Brand.magenta, 2.2),
      errorBorder: b(Colors.redAccent, 1.6),
      focusedErrorBorder: b(Colors.redAccent, 2.2),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
      children: [
        Center(child: Image.asset('assets/logo.png', height: 90)),
        const SizedBox(height: 8),
        Center(
          child: GradientText(_register ? 'Rejoins NMR VENTE' : 'Content de te revoir',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(height: 18),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Connexion')),
            ButtonSegment(value: true, label: Text('Inscription')),
          ],
          selected: {_register},
          onSelectionChanged: (s) => setState(() {
            _register = s.first;
            _info = null;
          }),
        ),
        if (_info != null)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Brand.cyan.withAlpha(40),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Brand.cyan, width: 1.6),
            ),
            child: Text(_info!, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        const SizedBox(height: 18),
        Form(
          key: _form,
          child: Column(children: [
            if (_register) ...[
              TextFormField(
                controller: _name,
                decoration: _dec('Nom affiché', Icons.person),
                validator: (v) =>
                    (v == null || v.trim().length < 2) ? 'Entre ton nom (2 lettres min.)' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _user,
                decoration: _dec('Pseudo unique', Icons.alternate_email),
                validator: (v) => RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch(v?.trim() ?? '')
                    ? null
                    : '3 à 20 caractères : lettres, chiffres, _',
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: _dec('E-mail', Icons.mail),
              validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '')
                  ? null
                  : 'E-mail invalide',
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _pass,
              obscureText: _hide,
              decoration: _dec('Mot de passe', Icons.lock,
                  suffix: IconButton(
                    icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _hide = !_hide),
                  )),
              validator: (v) =>
                  (v == null || v.length < 8) ? '8 caractères minimum' : null,
            ),
            if (_register) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _pass2,
                obscureText: _hide,
                decoration: _dec('Confirmer le mot de passe', Icons.lock_outline),
                validator: (v) => v != _pass.text ? 'Les mots de passe diffèrent' : null,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _accept,
                onChanged: (v) => setState(() => _accept = v ?? false),
                title: const Text(
                    'J\'accepte les conditions d\'utilisation et la politique de confidentialité',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              Wrap(spacing: 4, children: [
                TextButton(
                  onPressed: () => LegalService.open('conditions.html'),
                  child: const Text('Lire les conditions'),
                ),
                TextButton(
                  onPressed: () => LegalService.open('confidentialite.html'),
                  child: const Text('Lire la confidentialité'),
                ),
              ]),
            ],
          ]),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 54,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Brand.magenta,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                : Text(_register ? 'Créer mon compte' : 'Me connecter',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          ),
        ),
        const SizedBox(height: 16),
        const Row(children: [
          Expanded(child: Divider()),
          Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('ou')),
          Expanded(child: Divider()),
        ]),
        const SizedBox(height: 16),
        SizedBox(
          height: 54,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Brand.cyan, width: 2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: _busy ? null : _google,
            icon: const Icon(Icons.g_mobiledata, size: 34, color: Brand.cyan),
            label: const Text('Continuer avec Google',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ),
        ),
      ],
    );
  }
}
