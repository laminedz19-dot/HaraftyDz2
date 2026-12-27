import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';
import 'artisan_public_profile_screen.dart';

class ArtisanDirectoryScreen extends StatefulWidget {
  const ArtisanDirectoryScreen({super.key, required this.onLocaleChanged});
  final ValueChanged<Locale> onLocaleChanged;
  @override
  State<ArtisanDirectoryScreen> createState() => _ArtisanDirectoryScreenState();
}

class _ArtisanDirectoryScreenState extends State<ArtisanDirectoryScreen> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _wilayas = [];
  List<Map<String, dynamic>> _communes = [];
  List<Map<String, dynamic>> _artisans = [];
  String? _wilayaId;
  String? _communeId;
  bool _loading = true;
  String? _error;
  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _loadWilayas();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadWilayas() async {
    try {
      final rows = await _client.from('wilayas').select('id,code,name_ar,name_fr')
        .eq('is_active', true).order('code');
      if (mounted) {
        setState(() => _wilayas = List<Map<String, dynamic>>.from(rows));
        await _searchArtisans();
      }
    } catch (error) {
      if (mounted) setState(() { _error = 'تعذّر تحميل قائمة الحرفيين. حاول مجدداً.'; _loading = false; });
    }
  }

  Future<void> _selectWilaya(String? value) async {
    setState(() { _wilayaId = value; _communeId = null; _communes = []; });
    if (value != null) {
      try {
        final rows = await _client.from('communes').select('id,name_ar,name_fr')
          .eq('wilaya_id', value).eq('is_active', true).order('name_ar');
        if (mounted) setState(() => _communes = List<Map<String, dynamic>>.from(rows));
      } catch (error) {
        if (mounted) setState(() => _error = 'تعذّر تحميل قائمة الحرفيين. حاول مجدداً.');
      }
    }
    await _searchArtisans();
  }

  Future<void> _searchArtisans() async {
    setState(() { _loading = true; _error = null; });
    try {
      dynamic query = _client.from('artisan_directory').select();
      final term = _search.text.trim();
      if (term.isNotEmpty) query = query.ilike('display_name', '%$term%');
      if (_wilayaId != null) query = query.eq('wilaya_id', _wilayaId!);
      if (_communeId != null) query = query.eq('commune_id', _communeId!);
      final rows = await query.order('display_name').limit(50);
      if (mounted) setState(() { _artisans = List<Map<String, dynamic>>.from(rows); _loading = false; });
    } catch (error) {
      if (mounted) setState(() { _error = 'تعذّر تحميل قائمة الحرفيين. حاول مجدداً.'; _loading = false; });
    }
  }

  String _name(Map<String, dynamic> row, BuildContext context, String ar, String fr) =>
      row[AppText.isFrench(context) ? fr : ar]?.toString() ?? '';

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(fr ? 'Artisans' : 'الحرفيون'),
        actions: [
          IconButton(
            onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
            icon: const Icon(Icons.language),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchArtisans(),
              decoration: InputDecoration(
                hintText: fr ? 'Rechercher par nom' : 'ابحث باسم الحرفي',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(onPressed: _searchArtisans, icon: const Icon(Icons.arrow_forward)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _wilayaId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: fr ? 'Wilaya' : 'الولاية'),
                    items: [
                      DropdownMenuItem<String>(value: null, child: Text(fr ? 'Toutes' : 'كل الولايات')),
                      ..._wilayas.map((w) => DropdownMenuItem<String>(
                        value: w['id'].toString(),
                        child: Text("${w['code']} - ${_name(w, context, 'name_ar', 'name_fr')}"),
                      )),
                    ],
                    onChanged: _selectWilaya,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _communeId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: fr ? 'Commune' : 'البلدية'),
                    items: [
                      DropdownMenuItem<String>(value: null, child: Text(fr ? 'Toutes' : 'كل البلديات')),
                      ..._communes.map((c) => DropdownMenuItem<String>(
                        value: c['id'].toString(),
                        child: Text(_name(c, context, 'name_ar', 'name_fr')),
                      )),
                    ],
                    onChanged: _wilayaId == null ? null : (value) {
                      setState(() => _communeId = value);
                      _searchArtisans();
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
                : _artisans.isEmpty
                  ? Center(child: Text(fr ? 'Aucun artisan pour le moment.' : 'لا يوجد حرفيون مطابقون حالياً.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _artisans.length,
                      itemBuilder: (context, index) {
                        final artisan = _artisans[index];
                        final place = [
                          _name(artisan, context, 'commune_name_ar', 'commune_name_fr'),
                          _name(artisan, context, 'wilaya_name_ar', 'wilaya_name_fr'),
                        ].where((s) => s.isNotEmpty).join('، ');
                        final name = artisan['display_name']?.toString() ?? '';
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(child: Text(name.isNotEmpty ? name.substring(0, 1) : 'ح')),
                            title: Text(name),
                            subtitle: Text([
                              _name(artisan, context, 'category_name_ar', 'category_name_fr'),
                              place,
                            ].where((s) => s.isNotEmpty).join(' • ')),
                            trailing: artisan['is_verified'] == true
                              ? const Icon(Icons.verified, color: Colors.blue) : const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => ArtisanPublicProfileScreen(artisan: artisan),
                            )),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}
