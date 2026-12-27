import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

class ArtisanProfileScreen extends StatefulWidget {
  const ArtisanProfileScreen({super.key});

  @override
  State<ArtisanProfileScreen> createState() => _ArtisanProfileScreenState();
}

class _ArtisanProfileScreenState extends State<ArtisanProfileScreen> {
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _experience = TextEditingController();
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _wilayas = [];
  List<Map<String, dynamic>> _communes = [];
  String? _categoryId;
  String? _wilayaId;
  String? _communeId;
  bool _available = true;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _experience.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _client.from('profiles').select('display_name').eq('id', user.id).maybeSingle(),
        _client.from('artisan_profiles').select(
          'category_id,bio,experience_years,wilaya_id,commune_id,is_available',
        ).eq('user_id', user.id).maybeSingle(),
        _client.from('categories').select('id,name_ar,name_fr').eq('is_active', true).order('name_ar'),
        _client.from('wilayas').select('id,code,name_ar,name_fr').eq('is_active', true).order('code'),
      ]);

      final profile = results[0] as Map<String, dynamic>?;
      final artisan = results[1] as Map<String, dynamic>?;
      final categories = List<Map<String, dynamic>>.from(results[2] as List);
      final wilayas = List<Map<String, dynamic>>.from(results[3] as List);
      final wilayaId = artisan?['wilaya_id']?.toString();

      List<Map<String, dynamic>> communes = [];
      if (wilayaId != null) {
        final rows = await _client.from('communes')
            .select('id,name_ar,name_fr')
            .eq('wilaya_id', wilayaId)
            .eq('is_active', true)
            .order('name_ar');
        communes = List<Map<String, dynamic>>.from(rows);
      }

      _name.text = profile?['display_name']?.toString() ?? '';
      _bio.text = artisan?['bio']?.toString() ?? '';
      _experience.text = artisan?['experience_years']?.toString() ?? '';
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _wilayas = wilayas;
        _communes = communes;
        _categoryId = artisan?['category_id']?.toString();
        _wilayaId = wilayaId;
        _communeId = artisan?['commune_id']?.toString();
        _available = artisan?['is_available'] as bool? ?? true;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() {
        _error = 'تعذّر تحميل الملف الشخصي. حاول مجدداً.';
        _loading = false;
      });
    }
  }

  Future<void> _changeWilaya(String? value) async {
    setState(() {
      _wilayaId = value;
      _communeId = null;
      _communes = [];
    });
    if (value == null) return;
    try {
      final rows = await _client.from('communes')
          .select('id,name_ar,name_fr')
          .eq('wilaya_id', value)
          .eq('is_active', true)
          .order('name_ar');
      if (mounted) setState(() => _communes = List<Map<String, dynamic>>.from(rows));
    } catch (error) {
      if (mounted) _showMessage('تعذّر حفظ التغييرات. حاول مجدداً.', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _save() async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    final fr = AppText.isFrench(context);
    final name = _name.text.trim();
    final yearsText = _experience.text.trim();
    final years = yearsText.isEmpty ? null : int.tryParse(yearsText);

    if (name.isEmpty) {
      _showMessage(fr ? 'Veuillez saisir votre nom.' : 'يرجى إدخال اسمك.', isError: true);
      return;
    }
    if (yearsText.isNotEmpty && (years == null || years < 0 || years > 80)) {
      _showMessage(fr ? 'Expérience invalide (0 à 80).' : 'سنوات الخبرة غير صحيحة (من 0 إلى 80).', isError: true);
      return;
    }
    if (_communeId != null && _wilayaId == null) {
      _showMessage(fr ? 'Choisissez d’abord la wilaya.' : 'اختر الولاية أولاً.', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await _client.from('profiles').update({
        'display_name': name,
      }).eq('id', user.id);

      await _client.from('artisan_profiles').upsert({
        'user_id': user.id,
        'category_id': _categoryId,
        'bio': _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        'experience_years': years,
        'wilaya_id': _wilayaId,
        'commune_id': _communeId,
        'is_available': _available,
      }, onConflict: 'user_id');

      if (mounted) {
        _showMessage(fr ? 'Profil enregistré avec succès.' : 'تم حفظ ملفك بنجاح.');
      }
    } catch (error) {
      if (mounted) _showMessage('تعذّر حفظ التغييرات. حاول مجدداً.', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _localizedName(Map<String, dynamic> row, bool fr) =>
      row[fr ? 'name_fr' : 'name_ar']?.toString() ?? '';

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      appBar: AppBar(title: Text(fr ? 'Mon profil artisan' : 'ملفي كحرفي')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: Text(fr ? 'Réessayer' : 'إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    TextField(
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: fr ? 'Nom affiché' : 'الاسم الذي يظهر للزبائن',
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _categoryId,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: fr ? 'Métier / catégorie' : 'الحرفة / التخصص'),
                      items: [
                        DropdownMenuItem<String>(
                          value: null,
                          child: Text(fr ? 'Choisir une catégorie' : 'اختر التخصص'),
                        ),
                        ..._categories.map((item) => DropdownMenuItem<String>(
                          value: item['id'].toString(),
                          child: Text(_localizedName(item, fr)),
                        )),
                      ],
                      onChanged: (value) => setState(() => _categoryId = value),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _bio,
                      minLines: 3,
                      maxLines: 5,
                      decoration: InputDecoration(
                        labelText: fr ? 'Présentation et services' : 'نبذة عنك وخدماتك',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _experience,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: fr ? 'Années d’expérience' : 'سنوات الخبرة',
                        prefixIcon: const Icon(Icons.workspace_premium_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _wilayaId,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: fr ? 'Wilaya' : 'الولاية'),
                      items: [
                        DropdownMenuItem<String>(
                          value: null,
                          child: Text(fr ? 'Choisir une wilaya' : 'اختر الولاية'),
                        ),
                        ..._wilayas.map((item) => DropdownMenuItem<String>(
                          value: item['id'].toString(),
                          child: Text('${item['code']} - ${_localizedName(item, fr)}'),
                        )),
                      ],
                      onChanged: _changeWilaya,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _communeId,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: fr ? 'Commune' : 'البلدية'),
                      items: [
                        DropdownMenuItem<String>(
                          value: null,
                          child: Text(fr ? 'Choisir une commune' : 'اختر البلدية'),
                        ),
                        ..._communes.map((item) => DropdownMenuItem<String>(
                          value: item['id'].toString(),
                          child: Text(_localizedName(item, fr)),
                        )),
                      ],
                      onChanged: _wilayaId == null
                          ? null
                          : (value) => setState(() => _communeId = value),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _available,
                      onChanged: (value) => setState(() => _available = value),
                      title: Text(fr ? 'Disponible pour de nouveaux clients' : 'متاح لاستقبال زبائن جدد'),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(_saving
                          ? (fr ? 'Enregistrement...' : 'جارٍ الحفظ...')
                          : (fr ? 'Enregistrer le profil' : 'حفظ الملف')),
                    ),
                  ],
                ),
    );
  }
}
