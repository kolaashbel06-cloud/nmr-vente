import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../data/seller_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key});
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _price = TextEditingController();
  final _promo = TextEditingController();
  final _keywords = TextEditingController();
  final _tech = TextEditingController();

  List<Category> _cats = [];
  String? _categoryId;
  String _license = 'personal';
  final Set<String> _formats = {};
  PlatformFile? _cover;
  final List<PlatformFile> _previews = [];
  PlatformFile? _file;
  bool _rights = false;
  bool _busy = false;
  String _step = '';

  @override
  void initState() {
    super.initState();
    Repo.categories().then((c) {
      if (mounted) setState(() => _cats = c);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [_title, _desc, _price, _promo, _keywords, _tech]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  InputDecoration _dec(String label, {String? hint}) {
    OutlineInputBorder b(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c, width: w));
    return InputDecoration(
      labelText: label,
      hintText: hint,
      enabledBorder: b(Brand.violet, 1.6),
      focusedBorder: b(Brand.magenta, 2.2),
      errorBorder: b(Colors.redAccent, 1.6),
      focusedErrorBorder: b(Colors.redAccent, 2.2),
    );
  }

  Future<void> _pickCover() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image);
    final f = r?.files.single;
    if (f == null || f.path == null) return;
    final e = SellerService.ext(f.name);
    if (!SellerService.imageMime.containsKey(e)) {
      _toast('Couverture : JPG, PNG ou WEBP uniquement.');
      return;
    }
    if (f.size > SellerService.maxPreviewBytes) {
      _toast('Image trop lourde (5 Mo maximum).');
      return;
    }
    setState(() => _cover = f);
  }

  Future<void> _pickPreviews() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: true);
    if (r == null) return;
    for (final f in r.files) {
      if (f.path == null || _previews.length >= 5) continue;
      final e = SellerService.ext(f.name);
      if (!SellerService.imageMime.containsKey(e)) {
        _toast('${f.name} : format non accepté.');
        continue;
      }
      if (f.size > SellerService.maxPreviewBytes) {
        _toast('${f.name} : trop lourd (5 Mo maximum).');
        continue;
      }
      _previews.add(f);
    }
    setState(() {});
  }

  Future<void> _pickFile() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any);
    final f = r?.files.single;
    if (f == null || f.path == null) return;
    final e = SellerService.ext(f.name);
    if (!SellerService.fileMime.containsKey(e)) {
      _toast('Format non autorisé. Autorisés : ${SellerService.formatLabels.join(', ')}.');
      return;
    }
    if (f.size > SellerService.maxFileBytes) {
      _toast('Fichier trop lourd (50 Mo maximum).');
      return;
    }
    setState(() => _file = f);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_categoryId == null) {
      _toast('Choisis une catégorie.');
      return;
    }
    if (_formats.isEmpty) {
      _toast('Sélectionne au moins un format.');
      return;
    }
    if (_cover == null || _previews.isEmpty) {
      _toast('Ajoute une couverture et au moins un aperçu.');
      return;
    }
    if (_file == null) {
      _toast('Ajoute le fichier à vendre.');
      return;
    }
    if (!_rights) {
      _toast('Tu dois certifier détenir les droits sur cette création.');
      return;
    }
    setState(() {
      _busy = true;
      _step = 'Préparation…';
    });
    try {
      final promoText = _promo.text.trim();
      await SellerService.publish(
        title: _title.text,
        description: _desc.text,
        categoryId: _categoryId!,
        price: int.parse(_price.text.trim()),
        promoPrice: promoText.isEmpty ? null : int.parse(promoText),
        license: _license,
        formats: _formats.toList(),
        keywords: _keywords.text
            .split(',')
            .map((k) => k.trim().toLowerCase())
            .where((k) => k.isNotEmpty)
            .toList(),
        techInfo: _tech.text,
        cover: File(_cover!.path!),
        coverExt: SellerService.ext(_cover!.name),
        previews: _previews.map((p) => File(p.path!)).toList(),
        previewExts: _previews.map((p) => SellerService.ext(p.name)).toList(),
        file: File(_file!.path!),
        fileName: _file!.name,
        onStep: (s) {
          if (mounted) setState(() => _step = s);
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast(SellerService.friendly(e));
      }
    }
  }

  String _mb(int bytes) => '${(bytes / 1048576).toStringAsFixed(1)} Mo';

  Widget _thumb(PlatformFile f, {VoidCallback? onRemove, double size = 84}) => Stack(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.file(File(f.path!), width: size, height: size, fit: BoxFit.cover),
        ),
        if (onRemove != null)
          Positioned(
            top: 2,
            right: 2,
            child: GestureDetector(
              onTap: onRemove,
              child: const CircleAvatar(
                  radius: 11,
                  backgroundColor: Colors.black87,
                  child: Icon(Icons.close, size: 14, color: Colors.white)),
            ),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Publier un produit',
            style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
            children: [
              const SectionTitle('Informations', Brand.magenta),
              const SizedBox(height: 14),
              TextFormField(
                controller: _title,
                decoration: _dec('Titre'),
                validator: (v) =>
                    (v == null || v.trim().length < 3 || v.trim().length > 140)
                        ? '3 à 140 caractères'
                        : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _desc,
                maxLines: 5,
                decoration: _dec('Description détaillée'),
                validator: (v) =>
                    (v == null || v.trim().length < 20) ? '20 caractères minimum' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _categoryId,
                decoration: _dec('Catégorie'),
                items: [
                  for (final c in _cats) DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: _dec('Prix (FCFA)', hint: '0 = gratuit'),
                    validator: (v) => int.tryParse((v ?? '').trim()) == null
                        ? 'Nombre entier'
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _promo,
                    keyboardType: TextInputType.number,
                    decoration: _dec('Prix promo', hint: 'facultatif'),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return null;
                      final pr = int.tryParse(t);
                      final base = int.tryParse(_price.text.trim());
                      if (pr == null) return 'Nombre entier';
                      if (base != null && pr >= base) return 'Inférieur au prix';
                      return null;
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 26),
              const SectionTitle('Détails', Brand.orange),
              const SizedBox(height: 14),
              const Text('Formats disponibles',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final f in SellerService.formatLabels)
                  FilterChip(
                    label: Text(f, style: const TextStyle(fontWeight: FontWeight.w800)),
                    selected: _formats.contains(f),
                    selectedColor: Brand.violet.withAlpha(120),
                    onSelected: (v) => setState(() {
                      v ? _formats.add(f) : _formats.remove(f);
                    }),
                  ),
              ]),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _license,
                decoration: _dec('Licence d\'utilisation'),
                items: const [
                  DropdownMenuItem(value: 'personal', child: Text('Personnelle (non commerciale)')),
                  DropdownMenuItem(value: 'commercial', child: Text('Commerciale')),
                  DropdownMenuItem(value: 'extended', child: Text('Étendue')),
                ],
                onChanged: (v) => setState(() => _license = v ?? 'personal'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _keywords,
                decoration: _dec('Mots-clés', hint: 'séparés par des virgules'),
                validator: (v) => (v ?? '').split(',').where((k) => k.trim().isNotEmpty).isEmpty
                    ? 'Au moins un mot-clé'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tech,
                maxLines: 2,
                decoration: _dec('Infos techniques', hint: 'dimensions, logiciels nécessaires…'),
              ),
              const SizedBox(height: 26),
              const SectionTitle('Images', Brand.cyan),
              const SizedBox(height: 14),
              const Text('Couverture', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Row(children: [
                if (_cover != null) _thumb(_cover!),
                if (_cover != null) const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _pickCover,
                  icon: const Icon(Icons.image, color: Brand.cyan),
                  label: Text(_cover == null ? 'Choisir la couverture' : 'Changer'),
                ),
              ]),
              const SizedBox(height: 16),
              Text('Aperçus (${_previews.length}/5)',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < _previews.length; i++)
                  _thumb(_previews[i], onRemove: () => setState(() => _previews.removeAt(i))),
                if (_previews.length < 5)
                  OutlinedButton.icon(
                    onPressed: _pickPreviews,
                    icon: const Icon(Icons.add_photo_alternate, color: Brand.cyan),
                    label: const Text('Ajouter des aperçus'),
                  ),
              ]),
              const SizedBox(height: 26),
              const SectionTitle('Fichier à vendre', Brand.yellow),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _pickFile,
                icon: const Icon(Icons.upload_file, color: Brand.yellow),
                label: Text(_file == null
                    ? 'Choisir le fichier (50 Mo max)'
                    : '${_file!.name}  •  ${_mb(_file!.size)}'),
              ),
              const SizedBox(height: 6),
              const Text(
                'Le fichier est stocké en privé : seuls les acheteurs peuvent le télécharger.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _rights,
                onChanged: (v) => setState(() => _rights = v ?? false),
                title: const Text(
                    'Je certifie être l\'auteur ou détenir tous les droits sur cette création.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 12),
              if (_busy) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(_step, textAlign: TextAlign.center),
                const SizedBox(height: 12),
              ],
              SizedBox(
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.magenta,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: _busy ? null : _submit,
                  child: const Text('Envoyer en validation',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
