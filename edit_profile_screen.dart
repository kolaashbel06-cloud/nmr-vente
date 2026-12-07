import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../data/account_service.dart';
import '../data/seller_service.dart';
import '../theme/app_theme.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});
  final Map<String, dynamic> profile;
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _user;
  late final TextEditingController _country;
  late String _language;
  String? _avatar;
  bool _busy = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _name = TextEditingController(text: (p['display_name'] as String?) ?? '');
    _user = TextEditingController(text: (p['username'] as String?) ?? '');
    _country = TextEditingController(text: (p['country'] as String?) ?? '');
    _language = (p['language'] as String?) == 'en' ? 'en' : 'fr';
    _avatar = p['avatar_url'] as String?;
  }

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    _country.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  Future<void> _pickAvatar() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image);
    final f = r?.files.single;
    if (f == null || f.path == null) return;
    final ext = SellerService.ext(f.name);
    if (!SellerService.imageMime.containsKey(ext)) {
      _toast('Image JPG, PNG ou WEBP uniquement.');
      return;
    }
    if (f.size > 2 * 1024 * 1024) {
      _toast('Image trop lourde (2 Mo maximum).');
      return;
    }
    setState(() => _uploading = true);
    try {
      final url = await AccountService.uploadAvatar(File(f.path!), ext);
      if (mounted) setState(() => _avatar = url);
    } catch (e) {
      if (mounted) _toast(AccountService.friendly(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AccountService.updateProfile(
        displayName: _name.text,
        username: _user.text,
        country: _country.text,
        language: _language,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast(AccountService.friendly(e));
      }
    }
  }

  Future<void> _delete() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Supprimer mon compte'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(
              'Cette action est définitive : tu ne pourras plus te connecter. '
              'Tes produits seront retirés de la vente et tes données personnelles supprimées. '
              'Les achats déjà effectués par d\'autres restent valides, et l\'historique financier est conservé sous forme anonyme.'),
          const SizedBox(height: 12),
          const Text('Tape SUPPRIMER pour confirmer :'),
          TextField(controller: ctrl, textCapitalization: TextCapitalization.characters),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, ctrl.text.trim().toUpperCase() == 'SUPPRIMER'),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await AccountService.deleteAccount();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast(AccountService.friendly(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final initial = _name.text.isEmpty ? '?' : _name.text[0].toUpperCase();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Modifier mon profil', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 40), children: [
            Center(
              child: Stack(children: [
                CircleAvatar(
                  radius: 52,
                  backgroundColor: Brand.violet,
                  backgroundImage: _avatar != null ? NetworkImage(_avatar!) : null,
                  child: _avatar != null
                      ? null
                      : Text(initial,
                          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: GestureDetector(
                    onTap: _uploading ? null : _pickAvatar,
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: Brand.magenta,
                      child: _uploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.camera_alt, size: 18, color: Colors.white),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 22),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nom affiché', border: OutlineInputBorder()),
              validator: (v) => (v ?? '').trim().length < 2 ? '2 caractères minimum' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _user,
              decoration: const InputDecoration(labelText: 'Pseudo unique', border: OutlineInputBorder()),
              validator: (v) => RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch((v ?? '').trim())
                  ? null
                  : '3 à 20 caractères : lettres, chiffres, _',
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _country,
              decoration: const InputDecoration(labelText: 'Pays', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _language,
              decoration: const InputDecoration(labelText: 'Langue préférée', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'fr', child: Text('Français')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (v) => setState(() => _language = v ?? 'fr'),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 54,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.magenta,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Enregistrer', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 36),
            const Divider(),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.redAccent, width: 2),
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
              label: const Text('Supprimer mon compte',
                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w900)),
            ),
          ]),
        ),
      ),
    );
  }
}
