import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

class ArtisanServicesScreen extends StatefulWidget {
  const ArtisanServicesScreen({super.key});

  @override
  State<ArtisanServicesScreen> createState() => _ArtisanServicesScreenState();
}

class _ArtisanServicesScreenState extends State<ArtisanServicesScreen> {
  SupabaseClient get _client => Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _services;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    final user = _client.auth.currentUser;
    _services = user == null
        ? Future.value([])
        : _client.from('artisan_services')
            .select('id,title,description,price_min,price_max,is_active')
            .eq('artisan_id', user.id)
            .order('title')
            .then((rows) => List<Map<String, dynamic>>.from(rows));
  }

  void _message(String value, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(value),
      backgroundColor: error ? Theme.of(context).colorScheme.error : null,
    ));
  }

  Future<void> _editService({Map<String, dynamic>? service}) async {
    final fr = AppText.isFrench(context);
    final title = TextEditingController(text: service?['title']?.toString() ?? '');
    final description = TextEditingController(text: service?['description']?.toString() ?? '');
    final minPrice = TextEditingController(text: service?['price_min']?.toString() ?? '');
    final maxPrice = TextEditingController(text: service?['price_max']?.toString() ?? '');
    var active = service?['is_active'] as bool? ?? true;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(service == null
              ? (fr ? 'Ajouter un service' : 'إضافة خدمة')
              : (fr ? 'Modifier le service' : 'تعديل الخدمة')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  maxLength: 90,
                  decoration: InputDecoration(
                    labelText: fr ? 'Nom du service *' : 'اسم الخدمة *',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: description,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: InputDecoration(
                    labelText: fr ? 'Description (facultatif)' : 'وصف الخدمة (اختياري)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: minPrice,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: fr ? 'Prix minimum (DZD)' : 'السعر الأدنى (دج)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: maxPrice,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: fr ? 'Prix maximum (DZD)' : 'السعر الأعلى (دج)',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: active,
                  onChanged: (value) => setDialogState(() => active = value),
                  title: Text(fr ? 'Service actif' : 'الخدمة مفعّلة'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: Text(fr ? 'Annuler' : 'إلغاء'),
            ),
            FilledButton(
              onPressed: saving ? null : () async {
                final label = title.text.trim();
                final lowText = minPrice.text.trim().replaceAll(',', '.');
                final highText = maxPrice.text.trim().replaceAll(',', '.');
                final low = lowText.isEmpty ? null : double.tryParse(lowText);
                final high = highText.isEmpty ? null : double.tryParse(highText);
                if (label.isEmpty) {
                  _message(fr ? 'Le nom du service est obligatoire.' : 'اسم الخدمة إجباري.', error: true);
                  return;
                }
                if ((lowText.isNotEmpty && (low == null || low < 0)) ||
                    (highText.isNotEmpty && (high == null || high < 0)) ||
                    (low != null && high != null && high < low)) {
                  _message(fr ? 'Vérifiez les prix saisis.' : 'تحقق من الأسعار المدخلة.', error: true);
                  return;
                }
                setDialogState(() => saving = true);
                try {
                  final user = _client.auth.currentUser;
                  if (user == null) throw StateError('Not authenticated');
                  final payload = <String, dynamic>{
                    'artisan_id': user.id,
                    'title': label,
                    'description': description.text.trim().isEmpty ? null : description.text.trim(),
                    'price_min': low,
                    'price_max': high,
                    'is_active': active,
                  };
                  if (service == null) {
                    await _client.from('artisan_services').insert(payload);
                  } else {
                    await _client.from('artisan_services')
                        .update(payload..remove('artisan_id'))
                        .eq('id', service['id'].toString())
                        .eq('artisan_id', user.id);
                  }
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (mounted) {
                    setState(_refresh);
                    _message(fr ? 'Service enregistré.' : 'تم حفظ الخدمة.');
                  }
                } catch (error) {
                  if (mounted) _message('تعذّرت العملية. حاول مجدداً.', error: true);
                  setDialogState(() => saving = false);
                }
              },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(fr ? 'Enregistrer' : 'حفظ'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    description.dispose();
    minPrice.dispose();
    maxPrice.dispose();
  }

  Future<void> _deleteService(Map<String, dynamic> service) async {
    final fr = AppText.isFrench(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(fr ? 'Supprimer le service ?' : 'حذف الخدمة؟'),
        content: Text(fr
            ? 'Cette action supprimera définitivement ce service.'
            : 'سيتم حذف هذه الخدمة نهائياً.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(fr ? 'Annuler' : 'إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(fr ? 'Supprimer' : 'حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final user = _client.auth.currentUser;
      if (user == null) return;
      await _client.from('artisan_services')
          .delete()
          .eq('id', service['id'].toString())
          .eq('artisan_id', user.id);
      if (mounted) {
        setState(_refresh);
        _message(fr ? 'Service supprimé.' : 'تم حذف الخدمة.');
      }
    } catch (error) {
      if (mounted) _message('تعذّرت العملية. حاول مجدداً.', error: true);
    }
  }

  String _priceLabel(Map<String, dynamic> item, bool fr) {
    final low = item['price_min'];
    final high = item['price_max'];
    if (low == null && high == null) return fr ? 'Prix à convenir' : 'السعر حسب الاتفاق';
    if (low != null && high != null) return '$low – $high دج';
    if (low != null) return (fr ? 'À partir de ' : 'ابتداءً من ') + '$low دج';
    return (fr ? 'Jusqu’à ' : 'إلى غاية ') + '$high دج';
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      appBar: AppBar(title: Text(fr ? 'Mes services' : 'خدماتي')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editService(),
        icon: const Icon(Icons.add),
        label: Text(fr ? 'Ajouter' : 'إضافة خدمة'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _services,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('تعذّر تحميل الخدمات. حاول مجدداً.', textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => setState(_refresh),
                      child: Text(fr ? 'Réessayer' : 'إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.handyman_outlined, size: 54),
                    const SizedBox(height: 12),
                    Text(fr ? 'Aucun service pour le moment.' : 'لم تضف أي خدمة بعد.'),
                    const SizedBox(height: 8),
                    Text(
                      fr ? 'Ajoutez vos prestations et leurs tarifs indicatifs.'
                          : 'أضف الخدمات التي تقدمها وأسعارها التقريبية.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => setState(_refresh),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: rows.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = rows[index];
                final active = item['is_active'] as bool? ?? true;
                return Card(
                  child: ListTile(
                    isThreeLine: item['description'] != null,
                    title: Text(item['title'].toString()),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item['description'] != null) Text(item['description'].toString()),
                        const SizedBox(height: 4),
                        Text(_priceLabel(item, fr), style: Theme.of(context).textTheme.labelLarge),
                        Text(
                          active ? (fr ? 'Actif' : 'مفعّلة') : (fr ? 'Masqué' : 'مخفية'),
                          style: TextStyle(color: active ? Colors.green : Theme.of(context).colorScheme.outline),
                        ),
                      ],
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') _editService(service: item);
                        if (value == 'delete') _deleteService(item);
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(value: 'edit', child: Text(fr ? 'Modifier' : 'تعديل')),
                        PopupMenuItem(value: 'delete', child: Text(fr ? 'Supprimer' : 'حذف')),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
