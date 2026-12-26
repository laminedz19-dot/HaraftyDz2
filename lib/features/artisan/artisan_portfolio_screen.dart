import 'dart:math';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

class ArtisanPortfolioScreen extends StatefulWidget {
  const ArtisanPortfolioScreen({super.key});

  @override
  State<ArtisanPortfolioScreen> createState() => _ArtisanPortfolioScreenState();
}

class _ArtisanPortfolioScreenState extends State<ArtisanPortfolioScreen> {
  static const _bucket = 'artisan-portfolio';
  static const _maxBytes = 30 * 1024 * 1024;
  final _picker = ImagePicker();
  SupabaseClient get _client => Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _items;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final user = _client.auth.currentUser;
    _items = user == null
        ? Future.value([])
        : _client.from('artisan_portfolio_items')
            .select('id,artisan_id,media_type,storage_path,caption,sort_order,created_at')
            .eq('artisan_id', user.id)
            .order('sort_order')
            .order('created_at', ascending: false)
            .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? Theme.of(context).colorScheme.error : null,
    ));
  }

  String? _mimeFor(String extension, bool video) {
    final ext = extension.toLowerCase();
    if (video) {
      if (ext == 'mp4') return 'video/mp4';
      if (ext == 'mov' || ext == 'qt') return 'video/quicktime';
      return null;
    }
    switch (ext) {
      case 'jpg':
      case 'jpeg': return 'image/jpeg';
      case 'png': return 'image/png';
      case 'webp': return 'image/webp';
      default: return null;
    }
  }

  Future<void> _pickAndUpload({required bool video}) async {
    if (_busy) return;
    final fr = AppText.isFrench(context);
    try {
      final XFile? file = video
          ? await _picker.pickVideo(source: ImageSource.gallery)
          : await _picker.pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final extension = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : file.path.split('.').last.toLowerCase();
      final mime = _mimeFor(extension, video);
      if (mime == null) {
        _message(fr
            ? 'Format non pris en charge. Images: JPG, PNG, WebP. Vidéos: MP4, MOV.'
            : 'صيغة الملف غير مدعومة. الصور: JPG وPNG وWebP، والفيديو: MP4 وMOV.',
            error: true);
        return;
      }
      setState(() => _busy = true);
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > _maxBytes) {
        throw StateError(fr
            ? 'Le fichier doit être inférieur ou égal à 30 Mo.'
            : 'يجب ألا يتجاوز حجم الملف 30 ميغابايت.');
      }
      final user = _client.auth.currentUser;
      if (user == null) throw StateError('Not authenticated');
      final suffix = DateTime.now().microsecondsSinceEpoch.toString() +
          '-' + Random.secure().nextInt(1 << 32).toString();
      final path = user.id + '/' + suffix + '.' + extension;
      final storage = _client.storage.from(_bucket);
      await storage.uploadBinary(
        path, bytes,
        fileOptions: FileOptions(contentType: mime, upsert: false),
      );
      try {
        final rows = await _client.from('artisan_portfolio_items')
            .select('sort_order').eq('artisan_id', user.id)
            .order('sort_order', ascending: false).limit(1);
        final nextOrder = rows.isEmpty
            ? 0 : (rows.first['sort_order'] as num).toInt() + 1;
        await _client.from('artisan_portfolio_items').insert({
          'artisan_id': user.id,
          'media_type': video ? 'video' : 'image',
          'storage_path': path,
          'sort_order': nextOrder,
        });
      } catch (_) {
        await storage.remove([path]);
        rethrow;
      }
      if (mounted) setState(_reload);
      _message(fr ? 'Média ajouté à votre portfolio.' : 'تمت إضافة العمل إلى معرضك.');
    } catch (error) {
      _message(error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editItem(Map<String, dynamic> item) async {
    final fr = AppText.isFrench(context);
    final caption = TextEditingController(text: item['caption']?.toString() ?? '');
    final order = TextEditingController(text: item['sort_order'].toString());
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(fr ? 'Modifier le média' : 'تعديل العمل'),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: caption, maxLength: 180,
              decoration: InputDecoration(labelText: fr ? 'Légende' : 'وصف مختصر'),
            ),
            TextFormField(
              controller: order, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: fr ? 'Ordre d’affichage' : 'ترتيب العرض'),
              validator: (value) {
                final parsed = int.tryParse(value ?? '');
                return parsed == null || parsed < 0
                    ? (fr ? 'Entrez un nombre positif.' : 'أدخل رقماً صحيحاً موجباً.')
                    : null;
              },
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: Text(fr ? 'Annuler' : 'إلغاء')),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                final user = _client.auth.currentUser;
                if (user == null) throw StateError('Not authenticated');
                await _client.from('artisan_portfolio_items').update({
                  'caption': caption.text.trim().isEmpty ? null : caption.text.trim(),
                  'sort_order': int.parse(order.text.trim()),
                }).eq('id', item['id'].toString()).eq('artisan_id', user.id);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted) setState(_reload);
              } catch (error) {
                _message(error.toString(), error: true);
              }
            },
            child: Text(fr ? 'Enregistrer' : 'حفظ'),
          ),
        ],
      ),
    );
    caption.dispose();
    order.dispose();
  }

  Future<void> _deleteItem(Map<String, dynamic> item) async {
    final fr = AppText.isFrench(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(fr ? 'Supprimer ce média ?' : 'حذف هذا العمل؟'),
        content: Text(fr ? 'Le média sera retiré définitivement de votre portfolio.'
            : 'سيتم حذف هذا العمل نهائياً من معرضك.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(fr ? 'Annuler' : 'إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(fr ? 'Supprimer' : 'حذف')),
        ],
      ),
    );
    if (confirmed != true || _busy) return;
    setState(() => _busy = true);
    final user = _client.auth.currentUser;
    if (user == null) {
      setState(() => _busy = false);
      return;
    }
    final row = Map<String, dynamic>.from(item);
    try {
      await _client.from('artisan_portfolio_items').delete()
          .eq('id', row['id'].toString()).eq('artisan_id', user.id);
      try {
        await _client.storage.from(_bucket).remove([row['storage_path'].toString()]);
      } catch (storageError) {
        try {
          await _client.from('artisan_portfolio_items').insert(row);
        } catch (rollbackError) {
          throw StateError(fr
              ? 'Échec de suppression du fichier et de restauration du média: ' + rollbackError.toString()
              : 'تعذر حذف الملف واستعادة سجل المعرض: ' + rollbackError.toString());
        }
        throw StateError(fr
            ? 'Fichier non supprimé; l’élément a été restauré. ' + storageError.toString()
            : 'تعذر حذف الملف؛ تمت استعادة سجل المعرض. ' + storageError.toString());
      }
      if (mounted) setState(_reload);
      _message(fr ? 'Média supprimé.' : 'تم حذف العمل.');
    } catch (error) {
      _message(error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _mediaTile(Map<String, dynamic> item, bool fr) {
    final isVideo = item['media_type'] == 'video';
    final url = _client.storage.from(_bucket).getPublicUrl(item['storage_path'].toString());
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(
          aspectRatio: 1.15,
          child: isVideo
              ? Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Center(child: Icon(Icons.play_circle_outline, size: 54)),
                )
              : Image.network(url, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(Icons.broken_image_outlined, size: 38))),
        ),
        if ((item['caption'] ?? '').toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Text(item['caption'].toString(), maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(children: [
            IconButton(
              tooltip: fr ? 'Modifier' : 'تعديل',
              onPressed: _busy ? null : () => _editItem(item),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: fr ? 'Supprimer' : 'حذف',
              onPressed: _busy ? null : () => _deleteItem(item),
              icon: const Icon(Icons.delete_outline),
            ),
            const Spacer(),
            Text('#' + item['sort_order'].toString(),
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(width: 8),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      appBar: AppBar(title: Text(fr ? 'Mon portfolio' : 'معرض أعمالي')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(snapshot.error.toString(), textAlign: TextAlign.center),
            ));
          }
          final items = snapshot.data ?? [];
          return RefreshIndicator(
            onRefresh: () async {
              setState(_reload);
              await _items;
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(fr
                    ? 'Ajoutez des photos ou vidéos de vos réalisations (30 Mo maximum par fichier).'
                    : 'أضف صوراً أو فيديوهات لأعمالك المنجزة (30 ميغابايت كحد أقصى لكل ملف).'),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _pickAndUpload(video: false),
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(fr ? 'Ajouter une photo' : 'إضافة صورة'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _pickAndUpload(video: true),
                    icon: const Icon(Icons.video_library_outlined),
                    label: Text(fr ? 'Ajouter une vidéo' : 'إضافة فيديو'),
                  ),
                ]),
                if (_busy) const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: LinearProgressIndicator(),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(children: [
                      const Icon(Icons.photo_library_outlined, size: 56),
                      const SizedBox(height: 12),
                      Text(fr ? 'Votre portfolio est vide.' : 'معرض أعمالك فارغ حالياً.'),
                    ]),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2, crossAxisSpacing: 8,
                      mainAxisSpacing: 8, childAspectRatio: 0.78,
                    ),
                    itemBuilder: (context, index) => _mediaTile(items[index], fr),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
