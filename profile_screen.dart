import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../data/legal_service.dart';
import 'admin_screen.dart';
import 'support_screen.dart';
import 'auth_screen.dart';
import 'edit_profile_screen.dart';
import 'seller_screen.dart';

/// Onglet Profil : connexion si déconnecté, profil si connecté.
class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
        stream: AuthService.changes,
        builder: (_, __) => SafeArea(
          child: AuthService.user == null ? const AuthScreen() : const ProfileScreen(),
        ),
      );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<List<Map<String, dynamic>?>> _future;

  Future<List<Map<String, dynamic>?>> _load() => Future.wait<Map<String, dynamic>?>(
      [AuthService.myProfile(), AuthService.mySeller()]);

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  String _date(String iso) {
    final d = DateTime.parse(iso).toLocal();
    String t(int n) => n.toString().padLeft(2, '0');
    return '${t(d.day)}/${t(d.month)}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>?>>(
      future: _future,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (s.hasError) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.wifi_off, size: 40, color: Brand.magenta),
              const SizedBox(height: 10),
              const Text('Impossible de charger le profil.'),
              TextButton(
                  onPressed: () => setState(() => _future = _load()),
                  child: const Text('Réessayer')),
            ]),
          );
        }
        final profile = s.data![0] ?? {};
        final seller = s.data![1];
        final name = (profile['display_name'] as String?) ?? 'Utilisateur';
        final username = profile['username'] as String?;
        final avatar = profile['avatar_url'] as String?;
        return ListView(padding: const EdgeInsets.all(18), children: [
          const GradientText('Profil',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                gradient: Brand.hero, borderRadius: BorderRadius.circular(26)),
            child: Row(children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: Colors.white,
                backgroundImage: avatar != null ? NetworkImage(avatar) : null,
                child: avatar != null
                    ? null
                    : Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                        style: const TextStyle(
                            fontSize: 30, fontWeight: FontWeight.w900, color: Brand.violet)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                  if (username != null)
                    Text('@$username',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700)),
                  Text(AuthService.user?.email ?? '',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  if (profile['created_at'] != null)
                    Text('Membre depuis le ${_date(profile['created_at'] as String)}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              side: const BorderSide(color: Brand.violet, width: 2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            icon: const Icon(Icons.edit, color: Brand.violet),
            label: const Text('Modifier mon profil', style: TextStyle(fontWeight: FontWeight.w900)),
            onPressed: () async {
              final ok = await Navigator.push<bool>(context,
                  MaterialPageRoute(builder: (_) => EditProfileScreen(profile: profile)));
              if (ok == true && mounted) setState(() => _future = _load());
            },
          ),
          const SizedBox(height: 18),
          _sellerCard(seller),
          const SizedBox(height: 18),
          const _AdminEntry(),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: themeMode,
            builder: (_, mode, __) => Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Brand.violet, width: 2),
              ),
              child: SwitchListTile(
                secondary: const Icon(Icons.dark_mode, color: Brand.yellow),
                title: const Text('Mode sombre',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                value: mode == ThemeMode.dark,
                onChanged: (v) => setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _helpCard(),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              side: const BorderSide(color: Brand.orange, width: 2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            icon: const Icon(Icons.logout, color: Brand.orange),
            label: const Text('Se déconnecter',
                style: TextStyle(fontWeight: FontWeight.w900, color: Brand.orange)),
            onPressed: AuthService.signOut,
          ),
        ]);
      },
    );
  }

  Future<void> _openLegal(String file) async {
    final ok = await LegalService.open(file);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Cette page n\'est pas encore disponible. Réessaie bientôt.')));
    }
  }

  Widget _helpCard() => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Brand.cyan, width: 2),
        ),
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.support_agent, color: Brand.cyan),
            title: const Text('Aide et support', style: TextStyle(fontWeight: FontWeight.w900)),
            subtitle: const Text('Écris à l\'équipe, suis tes demandes'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const SupportScreen())),
          ),
          for (final e in LegalService.docs.entries)
            ListTile(
              dense: true,
              leading: const Icon(Icons.description_outlined, size: 20),
              title: Text(e.value),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => _openLegal(e.key),
            ),
        ]),
      );

  Widget _sellerCard(Map<String, dynamic>? seller) {
    String title;
    String text;
    Color color = Brand.cyan;
    Widget? action;

    if (seller == null) {
      title = 'Vends tes créations';
      text = 'Active ton espace vendeur pour publier tes créations et gagner de l\'argent.';
      action = FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
        icon: const Icon(Icons.storefront),
        label: const Text('Devenir vendeur',
            style: TextStyle(fontWeight: FontWeight.w900)),
        onPressed: _openSellerForm,
      );
    } else {
      switch (seller['status']) {
        case 'approved':
          title = seller['shop_name'] as String;
          text = 'Boutique active. Publie et gère tes créations.';
          color = Brand.cyan;
          action = FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
            icon: const Icon(Icons.dashboard_customize),
            label: const Text('Mon espace vendeur',
                style: TextStyle(fontWeight: FontWeight.w900)),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const SellerScreen())),
          );
          break;
        case 'rejected':
          title = 'Demande refusée';
          text = 'Ta demande vendeur n\'a pas été acceptée. Contacte le support.';
          color = Colors.redAccent;
          break;
        case 'suspended':
          title = 'Boutique suspendue';
          text = 'Ta boutique est suspendue. Contacte le support.';
          color = Colors.redAccent;
          break;
        default:
          title = 'Demande en cours';
          text = 'Ta demande pour « ${seller['shop_name']} » est en attente de validation.';
          color = Brand.yellow;
      }
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color, width: 2),
        color: color.withAlpha(30),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.storefront, color: color),
          const SizedBox(width: 10),
          Expanded(
              child: Text(title,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        ]),
        const SizedBox(height: 8),
        Text(text),
        if (action != null) ...[const SizedBox(height: 14), action],
      ]),
    );
  }

  Future<void> _openSellerForm() async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _SellerForm(),
    );
    if (done == true && mounted) setState(() => _future = _load());
  }
}

class _SellerForm extends StatefulWidget {
  const _SellerForm();
  @override
  State<_SellerForm> createState() => _SellerFormState();
}

class _SellerFormState extends State<_SellerForm> {
  final _form = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _bio = TextEditingController();
  bool _accept = false;
  bool _busy = false;

  @override
  void dispose() {
    _shop.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    if (!_accept) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Accepte les règles vendeurs pour continuer.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await AuthService.becomeSeller(_shop.text, _bio.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AuthService.friendly(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            22, 0, 22, MediaQuery.of(context).viewInsets.bottom + 24),
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Devenir vendeur',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 16),
            TextFormField(
              controller: _shop,
              decoration: const InputDecoration(
                  labelText: 'Nom de ta boutique', border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().length < 3) ? '3 caractères minimum' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bio,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'Présentation', border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().length < 10) ? '10 caractères minimum' : null,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _accept,
              onChanged: (v) => setState(() => _accept = v ?? false),
              title: const Text(
                  'Je certifie détenir les droits sur mes créations et j\'accepte les règles vendeurs',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                    : const Text('Envoyer ma demande',
                        style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ]),
        ),
      );
}


class _AdminEntry extends StatelessWidget {
  const _AdminEntry();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
        future: AuthService.myRoles(),
        builder: (c, s) {
          final roles = s.data ?? [];
          if (roles.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Brand.yellow, width: 2),
                color: Brand.yellow.withAlpha(30),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.admin_panel_settings, color: Brand.yellow),
                  SizedBox(width: 10),
                  Text('Administration',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                ]),
                const SizedBox(height: 8),
                const Text('Valide les paiements et les produits.'),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
                  icon: const Icon(Icons.dashboard),
                  label: const Text('Ouvrir', style: TextStyle(fontWeight: FontWeight.w900)),
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => AdminScreen(roles: roles))),
                ),
              ]),
            ),
          );
        },
      );
}
