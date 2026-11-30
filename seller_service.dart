import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

final _c = Supabase.instance.client;

class SellerProduct {
  SellerProduct({
    required this.id,
    required this.title,
    required this.price,
    required this.currency,
    required this.status,
    this.reason,
    this.coverUrl,
    this.sales = 0,
  });
  final String id;
  final String title;
  final num price;
  final String currency;
  final String status;
  final String? reason;
  final String? coverUrl;
  final int sales;
}

/// Publication et gestion des produits du vendeur.
class SellerService {
  static const maxFileBytes = 50 * 1024 * 1024;
  static const maxPreviewBytes = 5 * 1024 * 1024;

  static const fileMime = <String, String>{
    'pdf': 'application/pdf',
    'png': 'image/png',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'svg': 'image/svg+xml',
    'psd': 'image/vnd.adobe.photoshop',
    'ai': 'application/postscript',
    'eps': 'application/postscript',
    'zip': 'application/zip',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'mp4': 'video/mp4',
  };

  static const imageMime = <String, String>{
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };

  static const formatLabels = [
    'PDF', 'PNG', 'JPG', 'SVG', 'PSD', 'AI', 'EPS', 'ZIP', 'PPTX', 'DOCX', 'XLSX', 'MP4'
  ];

  static String ext(String name) =>
      name.contains('.') ? name.split('.').last.toLowerCase() : '';

  static String safeName(String n) => n.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  static Future<List<SellerProduct>> myProducts() async {
    final rows = await _c
        .from('products')
        .select('id,title,price,currency,status,rejection_reason,cover_path,sales_count')
        .eq('seller_id', _c.auth.currentUser!.id)
        .order('created_at', ascending: false);
    return rows.map<SellerProduct>((r) {
      final cover = r['cover_path'] as String?;
      return SellerProduct(
        id: r['id'] as String,
        title: r['title'] as String,
        price: r['price'] as num,
        currency: r['currency'] as String,
        status: r['status'] as String,
        reason: r['rejection_reason'] as String?,
        coverUrl: cover == null ? null : _c.storage.from('previews').getPublicUrl(cover),
        sales: (r['sales_count'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  static Future<void> _upload(String bucket, String path, File f, String mime) =>
      _c.storage.from(bucket).upload(path, f,
          fileOptions: FileOptions(contentType: mime, upsert: true));

  /// Crée le produit, envoie les fichiers, puis le soumet à la validation.
  static Future<void> publish({
    required String title,
    required String description,
    required String categoryId,
    required num price,
    num? promoPrice,
    required String license,
    required List<String> formats,
    required List<String> keywords,
    String? techInfo,
    required File cover,
    required String coverExt,
    required List<File> previews,
    required List<String> previewExts,
    required File file,
    required String fileName,
    void Function(String)? onStep,
  }) async {
    final uid = _c.auth.currentUser!.id;
    onStep?.call('Création du produit…');
    final row = await _c
        .from('products')
        .insert({
          'seller_id': uid,
          'category_id': categoryId,
          'title': title.trim(),
          'description': description.trim(),
          'price': price,
          'promo_price': promoPrice,
          'currency': 'XOF',
          'license': license,
          'formats': formats,
          'keywords': keywords,
          'tech_info': (techInfo ?? '').trim().isEmpty ? null : techInfo!.trim(),
          'status': 'draft',
        })
        .select('id')
        .single();
    final id = row['id'] as String;

    try {
      onStep?.call('Envoi de la couverture…');
      final coverPath = '$uid/$id/cover.$coverExt';
      await _upload('previews', coverPath, cover, imageMime[coverExt]!);
      await _c.from('products').update({'cover_path': coverPath}).eq('id', id);

      final previewRows = <Map<String, dynamic>>[];
      for (var i = 0; i < previews.length; i++) {
        onStep?.call('Envoi des aperçus (${i + 1}/${previews.length})…');
        final p = '$uid/$id/preview_$i.${previewExts[i]}';
        await _upload('previews', p, previews[i], imageMime[previewExts[i]]!);
        previewRows.add({'product_id': id, 'storage_path': p, 'sort_order': i});
      }
      if (previewRows.isNotEmpty) {
        await _c.from('product_previews').insert(previewRows);
      }

      onStep?.call('Envoi du fichier à vendre…');
      final e = ext(fileName);
      final filePath = '$uid/$id/${safeName(fileName)}';
      await _upload('product-files', filePath, file, fileMime[e]!);
      await _c.from('product_files').insert({
        'product_id': id,
        'storage_path': filePath,
        'file_name': fileName,
        'mime_type': fileMime[e]!,
        'size_bytes': await file.length(),
      });

      onStep?.call('Envoi en validation…');
      await _c.rpc('submit_product', params: {'p_product_id': id});
    } catch (e) {
      // On retire le brouillon incomplet pour ne pas laisser de produit cassé.
      try {
        await _c.from('products').delete().eq('id', id);
      } catch (_) {}
      rethrow;
    }
  }

  static String friendly(Object e) {
    final m = e.toString().toLowerCase();
    if (m.contains('row-level security') || m.contains('violates row')) {
      return 'Ton compte vendeur n\'est pas encore validé.';
    }
    if (m.contains('mime') || m.contains('not supported')) {
      return 'Format de fichier refusé par le serveur.';
    }
    if (m.contains('exceeded') || m.contains('too large') || m.contains('payload')) {
      return 'Fichier trop volumineux.';
    }
    if (m.contains('socket') || m.contains('network') || m.contains('host')) {
      return 'Pas de connexion Internet.';
    }
    return 'Publication impossible. Réessaie.';
  }
}
