import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/widgets/sticky_bottom_action.dart';

import '../../core/app_text.dart';

class ArtisanServicesScreen extends StatefulWidget {
  const ArtisanServicesScreen({super.key, required this.onLocaleChanged});

  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<ArtisanServicesScreen> createState() => _ArtisanServicesScreenState();
}

class _ArtisanServicesScreenState extends State<ArtisanServicesScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _services = [];
  bool _loading = true;
  String? _error;
  int _loadRevision = 0;
  int _sessionRevision = 0;
  String? _sessionUserId;
  StreamSubscription<AuthState>? _authSubscription;
  bool get _fr => AppText.isFrench(context);

  @override
  void initState() {
    super.initState();
    _sessionUserId = _client.auth.currentUser?.id;
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      final nextUserId = state.session?.user.id;
      if (nextUserId == _sessionUserId) return;
      _sessionUserId = nextUserId;
      _sessionRevision++;
      _loadRevision++;
      if (!mounted) return;
      setState(() {
        _services = [];
        _error = null;
        _loading = nextUserId != null;
      });
      if (nextUserId != null) _load();
    });
    _load();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final userId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    final revision = ++_loadRevision;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _services = [];
          _loading = false;
          _error = null;
        });
      }
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client.from('artisan_services')
          .select('id,title,description,price_min,price_max,is_active')
          .eq('artisan_id', userId)
          .order('title');
      if (!mounted ||
          _client.auth.currentUser?.id != userId ||
          revision != _loadRevision ||
          sessionRevision != _sessionRevision) return;
      setState(() {
        _services = rows.cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (_) {
      if (!mounted ||
          _client.auth.currentUser?.id != userId ||
          revision != _loadRevision ||
          sessionRevision != _sessionRevision) return;
      setState(() {
        _loading = false;
        _error = _fr ? 'Impossible de charger vos services.' : 'تعذّر تحميل خدماتك. حاول مجدداً.';
      });
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? service]) async {
    final userId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (userId == null) return;
    final title = TextEditingController(text: service?['title']?.toString() ?? '');
    final description = TextEditingController(text: service?['description']?.toString() ?? '');
    final min = TextEditingController(text: service?['price_min']?.toString() ?? '');
    final max = TextEditingController(text: service?['price_max']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(service == null ? (_fr ? 'Ajouter un service' : 'إضافة خدمة جديدة') : (_fr ? 'Modifier le service' : 'تعديل الخدمة'), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                TextFormField(controller: title, maxLength: 90, decoration: InputDecoration(labelText: _fr ? 'Titre *' : 'عنوان الخدمة *', border: const OutlineInputBorder()), validator: (v) => v == null || v.trim().isEmpty ? (_fr ? 'Champ obligatoire' : 'هذا الحقل إجباري') : null),
                const SizedBox(height: 12),
                TextFormField(controller: description, maxLength: 500, minLines: 2, maxLines: 4, decoration: InputDecoration(labelText: _fr ? 'Description' : 'وصف الخدمة', border: const OutlineInputBorder())),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: TextFormField(controller: min, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: _fr ? 'Prix minimum (DA)' : 'السعر الأدنى (دج)', border: const OutlineInputBorder()), validator: (v) => v != null && v.trim().isNotEmpty && (double.tryParse(v.replaceAll(',', '.')) == null || double.parse(v.replaceAll(',', '.')) < 0) ? (_fr ? 'Prix invalide' : 'سعر غير صحيح') : null)),
                  const SizedBox(width: 10),
                  Expanded(child: TextFormField(controller: max, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: _fr ? 'Prix maximum (DA)' : 'السعر الأقصى (دج)', border: const OutlineInputBorder()), validator: (v) => v != null && v.trim().isNotEmpty && (double.tryParse(v.replaceAll(',', '.')) == null || double.parse(v.replaceAll(',', '.')) < 0) ? (_fr ? 'Prix invalide' : 'سعر غير صحيح') : null)),
                ]),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    if (_client.auth.currentUser?.id != userId || sessionRevision != _sessionRevision) {
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                      return;
                    }
                    final low = double.tryParse(min.text.trim().replaceAll(',', '.'));
                    final high = double.tryParse(max.text.trim().replaceAll(',', '.'));
                    if (low != null && high != null && high < low) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_fr ? 'Le prix maximum doit dépasser le minimum.' : 'السعر الأقصى يجب أن يكون أكبر من أو يساوي السعر الأدنى.')));
                      return;
                    }
                    try {
                      final payload = {
                        'artisan_id': userId,
                        'title': title.text.trim(),
                        'description': description.text.trim().isEmpty ? null : description.text.trim(),
                        'price_min': low,
                        'price_max': high,
                      };
                      if (service == null) {
                        await _client.from('artisan_services').insert(payload);
                      } else {
                        await _client.from('artisan_services').update(payload).eq('id', service['id']).eq('artisan_id', userId);
                      }
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                      if (mounted && _client.auth.currentUser?.id == userId && sessionRevision == _sessionRevision) {
                        await _load();
                      }
                    } catch (_) {
                      if (sheetContext.mounted && _client.auth.currentUser?.id == userId && sessionRevision == _sessionRevision) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(SnackBar(content: Text(_fr ? 'Enregistrement impossible.' : 'تعذّر حفظ الخدمة. حاول مجدداً.')));
                      }
                    }
                  },
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                  child: Text(_fr ? 'Enregistrer' : 'حفظ'),
                ),
              ]),
            ),
          ),
      ),
    );
    title.dispose(); description.dispose(); min.dispose(); max.dispose();
  }

  Future<void> _toggle(Map<String, dynamic> service, bool active) async {
    final userId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (userId == null) return;
    try {
      await _client.from('artisan_services').update({'is_active': active})
          .eq('id', service['id'])
          .eq('artisan_id', userId);
      if (!mounted || _client.auth.currentUser?.id != userId || sessionRevision != _sessionRevision) return;
      await _load();
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == userId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_fr ? 'Modification impossible.' : 'تعذّر تحديث الخدمة.')));
      }
    }
  }

  Future<void> _delete(Map<String, dynamic> service) async {
    final userId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (userId == null) return;
    final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(_fr ? 'Supprimer ce service ?' : 'حذف هذه الخدمة؟'),
      content: Text(service['title'].toString()),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_fr ? 'Annuler' : 'إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(_fr ? 'Supprimer' : 'حذف')),
      ],
    ));
    if (confirm != true || !mounted || _client.auth.currentUser?.id != userId || sessionRevision != _sessionRevision) return;
    try {
      await _client.from('artisan_services').delete()
          .eq('id', service['id'])
          .eq('artisan_id', userId);
      if (!mounted || _client.auth.currentUser?.id != userId || sessionRevision != _sessionRevision) return;
      await _load();
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == userId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_fr ? 'Suppression impossible.' : 'تعذّر حذف الخدمة.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(fr ? 'Mes services' : 'خدماتي'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            TextButton(onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')), child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white))),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  children: [
                    if (_error != null) Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(_error!, style: const TextStyle(color: Colors.red)),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(fr ? 'Réessayer' : 'إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                    if (_error == null && _services.isEmpty) Padding(
                      padding: const EdgeInsets.only(top: 80),
                      child: Column(children: [
                        const Icon(Icons.home_repair_service_outlined, size: 58, color: Color(0xFF193A63)),
                        const SizedBox(height: 12),
                        Text(fr ? 'Aucun service pour le moment' : 'لم تضف أي خدمة بعد', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(fr ? 'Ajoutez vos prestations pour les présenter aux clients.' : 'أضف الخدمات التي تقدمها حتى تظهر للزبائن.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
                      ]),
                    ),
                    ..._services.map((service) {
                      final low = service['price_min']?.toString();
                      final high = service['price_max']?.toString();
                      final price = low == null && high == null
                          ? (fr ? 'Prix sur devis' : 'السعر حسب الاتفاق')
                          : '${low ?? '—'} - ${high ?? '—'} دج';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(service['title'].toString(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
                              PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') _openEditor(service);
                                  if (value == 'delete') _delete(service);
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(value: 'edit', child: Text(fr ? 'Modifier' : 'تعديل')),
                                  PopupMenuItem(value: 'delete', child: Text(fr ? 'Supprimer' : 'حذف')),
                                ],
                              ),
                            ]),
                            if ((service['description'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(service['description'].toString())),
                            const SizedBox(height: 8),
                            Text(price, style: const TextStyle(color: Color(0xFF193A63), fontWeight: FontWeight.w600)),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              value: service['is_active'] as bool,
                              activeColor: const Color(0xFF193A63),
                              title: Text(fr ? 'Visible aux clients' : 'إظهار الخدمة للزبائن'),
                              onChanged: (value) => _toggle(service, value),
                            ),
                          ]),
                        ),
                      );
                    }),
                  ],
                ),
              ),
        bottomNavigationBar: StickyBottomAction(
          label: fr ? 'Ajouter un service' : 'إضافة خدمة',
          icon: Icons.add,
          onPressed: () => _openEditor(),
        ),
      ),
    );
  }
}
