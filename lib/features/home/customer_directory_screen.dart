import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_text.dart';
import '../../core/search_text.dart';
import 'artisan_details_screen.dart';
import 'artisan_profile_screen.dart';
import 'customer_requests_screen.dart';
import 'notifications_screen.dart';

class CustomerDirectoryScreen extends StatefulWidget {
  const CustomerDirectoryScreen({super.key, required this.onLocaleChanged, this.isGuest = false, this.onRequireSignIn, this.onRoleChanged});

  final ValueChanged<Locale> onLocaleChanged;
  final bool isGuest;
  final VoidCallback? onRequireSignIn;
  final VoidCallback? onRoleChanged;

  @override
  State<CustomerDirectoryScreen> createState() => _CustomerDirectoryScreenState();
}

class _CustomerDirectoryScreenState extends State<CustomerDirectoryScreen> {
  final _search = TextEditingController();
  late Future<List<dynamic>> _referencesFuture;
  late Future<List<dynamic>> _artisansFuture;
  String? _wilayaId;
  String? _communeId;
  List<Map<String, dynamic>> _communes = [];
  String? _categoryId;
  int _revision = 0;
  String _searchTerm = '';
  Timer? _searchDebounce;
  static const int _pageSize = 10;
  int _visibleCount = _pageSize;
  late Future<int> _unreadCountFuture;
  late final StreamSubscription<AuthState> _authSubscription;
  int _sessionRevision = 0;
  String? _activeUserId;

  SupabaseClient get _client => Supabase.instance.client;

  Future<int> _loadUnreadCount() async {
    final user = _client.auth.currentUser;
    final revision = _sessionRevision;
    if (user == null) return 0;
    final userId = user.id;
    final response = await _client
        .from('notifications')
        .select('id')
        .eq('user_id', userId)
        .isFilter('read_at', null)
        .count(CountOption.exact);
    if (!mounted ||
        revision != _sessionRevision ||
        _client.auth.currentUser?.id != userId) return 0;
    return response.count;
  }

  @override
  void initState() {
    super.initState();
    _activeUserId = _client.auth.currentUser?.id;
    _unreadCountFuture = _loadUnreadCount();
    _referencesFuture = _loadReferences();
    _artisansFuture = _loadArtisans();
    _search.addListener(_onSearchChanged);
    _authSubscription = _client.auth.onAuthStateChange.listen((data) {
      final nextUserId = data.session?.user.id;
      if (nextUserId == _activeUserId) return;
      _activeUserId = nextUserId;
      _sessionRevision++;
      if (!mounted) return;
      setState(() => _unreadCountFuture = _loadUnreadCount());
    });
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _searchTerm = normalizeSearchText(_search.text);
        _visibleCount = _pageSize;
      });
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _openArtisanRegistration() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      widget.onRequireSignIn?.call();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArtisanProfileScreen(
          displayName: user.userMetadata?['full_name']?.toString() ??
              user.email ??
              'حرفي حرفتي',
          onLocaleChanged: widget.onLocaleChanged,
          onArtisanActivated: () {
            Navigator.of(context).pop();
            widget.onRoleChanged?.call();
          },
        ),
      ),
    );
  }

  Future<List<dynamic>> _loadReferences() async {
    final results = await Future.wait([
      _client.from('categories').select('id,name_ar,name_fr').eq('is_active', true).order('name_ar'),
      _client.from('wilayas').select('id,code,name_ar,name_fr').eq('is_active', true).order('code', ascending: true),
    ]);
    return results;
  }

  Future<List<dynamic>> _loadArtisans() async {
    var query = _client
        .from('artisan_profiles')
        .select('user_id,bio,experience_years,is_available,verified_at,profiles!inner(display_name,phone),categories(name_ar,name_fr),wilayas(name_ar,name_fr),communes(name_ar,name_fr),artisan_services(title,description,price_min,price_max,is_active),reviews(rating)')
        .eq('is_available', true);
    if (_wilayaId != null) query = query.eq('wilaya_id', _wilayaId!);
    if (_communeId != null) query = query.eq('commune_id', _communeId!);
    if (_categoryId != null) query = query.eq('category_id', _categoryId!);
    final rows = await query;
    double ratingOf(dynamic item) {
      final reviews = (item['reviews'] as List<dynamic>? ?? []);
      if (reviews.isEmpty) return 0;
      final total = reviews.fold<double>(
        0,
        (sum, review) => sum + ((review['rating'] as num?)?.toDouble() ?? 0),
      );
      return total / reviews.length;
    }

    rows.sort((left, right) {
      final leftVerified = left['verified_at'] != null;
      final rightVerified = right['verified_at'] != null;
      if (leftVerified != rightVerified) return rightVerified ? 1 : -1;
      final ratingComparison = ratingOf(right).compareTo(ratingOf(left));
      if (ratingComparison != 0) return ratingComparison;
      final leftExperience = (left['experience_years'] as num?)?.toDouble() ?? 0;
      final rightExperience = (right['experience_years'] as num?)?.toDouble() ?? 0;
      return rightExperience.compareTo(leftExperience);
    });
    return rows;
  }

  Future<void> _applyFilters({String? wilayaId, String? communeId, String? categoryId, bool clearWilaya = false, bool clearCommune = false, bool clearCategory = false}) async {
    final nextWilaya = clearWilaya ? null : (wilayaId ?? _wilayaId);
    final wilayaChanged = nextWilaya != _wilayaId;
    setState(() {
      _wilayaId = nextWilaya;
      if (clearWilaya || wilayaChanged) _communeId = null;
      if (clearCommune || clearWilaya) _communeId = null;
      else if (communeId != null) _communeId = communeId;
      if (clearCategory) _categoryId = null;
      else if (categoryId != null) _categoryId = categoryId;
      if (clearWilaya) _communes = [];
      _artisansFuture = _loadArtisans();
      _visibleCount = _pageSize;
      _revision++;
    });
    if (nextWilaya != null && (clearWilaya == false) && (wilayaId != null)) {
      try {
        final rows = await _client.from('communes').select('id,code,name_ar,name_fr').eq('wilaya_id', nextWilaya).eq('is_active', true).order('code', ascending: true);
        if (mounted && _wilayaId == nextWilaya) setState(() => _communes = rows.cast<Map<String, dynamic>>());
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppText.get(context, 'تعذّر تحميل البلديات.', 'Impossible de charger les communes.'))));
      }
    }
  }

  String _name(Map<String, dynamic>? data, bool fr) {
    if (data == null) return '';
    return (fr ? data['name_fr'] : data['name_ar'])?.toString() ??
        data['name_ar']?.toString() ??
        '';
  }

  String? _phoneForContact(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    var digits = raw.replaceAll(RegExp(r'[^0-9+]'), '').replaceAll('+', '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.startsWith('0')) digits = '213${digits.substring(1)}';
    if (digits.length < 8 || digits.length > 15) return null;
    return digits;
  }

  Future<void> _contactArtisan(String? rawPhone, {required bool whatsapp}) async {
    final phone = _phoneForContact(rawPhone);
    if (phone == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppText.get(context, 'رقم الهاتف غير متوفر أو غير صحيح.', 'Numéro de téléphone indisponible ou invalide.')),
      ));
      return;
    }
    final uri = whatsapp
        ? Uri.parse('https://wa.me/$phone')
        : Uri(scheme: 'tel', path: phone);
    try {
      final opened = await launchUrl(uri, mode: whatsapp ? LaunchMode.externalApplication : LaunchMode.platformDefault);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppText.get(context, 'تعذّر فتح تطبيق الاتصال.', 'Impossible d’ouvrir l’application de contact.')),
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppText.get(context, 'تعذّر فتح تطبيق الاتصال.', 'Impossible d’ouvrir l’application de contact.')),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    final direction = fr ? TextDirection.ltr : TextDirection.rtl;
    return Directionality(
      textDirection: direction,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: const Text('حرفتي DZ'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            if (!widget.isGuest)
              IconButton(
                tooltip: fr ? 'Mes demandes' : 'طلباتي',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => CustomerRequestsScreen(onLocaleChanged: widget.onLocaleChanged)),
                ),
                icon: const Icon(Icons.receipt_long_outlined),
              ),
            if (!widget.isGuest)
              IconButton(
                tooltip: fr ? 'Join as an artisan' : 'التسجيل كحرفي',
                onPressed: _openArtisanRegistration,
                icon: const Icon(Icons.handyman_outlined),
              ),
            if (!widget.isGuest)
              FutureBuilder<int>(
                key: ValueKey(_sessionRevision),
                future: _unreadCountFuture,
                builder: (context, snapshot) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      tooltip: fr ? 'Notifications' : 'الإشعارات',
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => NotificationsScreen(onLocaleChanged: widget.onLocaleChanged),
                        ));
                        if (mounted) setState(() => _unreadCountFuture = _loadUnreadCount());
                      },
                      icon: const Icon(Icons.notifications_outlined),
                    ),
                    if ((snapshot.data ?? 0) > 0)
                      Positioned(
                        top: 7,
                        right: 7,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(color: const Color(0xFFD64545), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.2)),
                          child: Text(snapshot.data! > 99 ? '99+' : snapshot.data.toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                        ),
                      ),
                  ],
                ),
              ),
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
            if (widget.isGuest)
              TextButton.icon(
                onPressed: widget.onRequireSignIn,
                icon: const Icon(Icons.login_rounded, color: Colors.white),
                label: Text(fr ? 'Connexion' : 'تسجيل الدخول', style: const TextStyle(color: Colors.white)),
              )
            else
              IconButton(
                tooltip: fr ? 'Déconnexion' : 'تسجيل الخروج',
                onPressed: () => _client.auth.signOut(),
                icon: const Icon(Icons.logout_rounded),
              ),
          ],
        ),
        body: SafeArea(
          child: FutureBuilder<List<dynamic>>(
            future: _referencesFuture,
            builder: (context, references) {
              if (references.hasError) {
                return _MessageState(
                  message: fr ? 'Impossible de charger les filtres.' : 'تعذّر تحميل خيارات البحث.',
                  actionLabel: fr ? 'Réessayer' : 'إعادة المحاولة',
                  onAction: () => setState(() => _referencesFuture = _loadReferences()),
                );
              }
              if (!references.hasData) return const Center(child: CircularProgressIndicator());
              final categories = references.data![0] as List<dynamic>;
              final wilayas = references.data![1] as List<dynamic>;
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF102744), Color(0xFF245B91)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fr ? 'Trouvez le bon artisan' : 'اعثر على الحرفي المناسب',
                          style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          fr ? 'Recherchez des professionnels et des services près de chez vous.' : 'ابحث عن الحرفيين والخدمات المتاحة في ولايتك.',
                          style: const TextStyle(color: Colors.white70, height: 1.5),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _search,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: fr ? 'Nom, métier ou service' : 'اسم الحرفي أو المهنة أو الخدمة',
                            prefixIcon: const Icon(Icons.search_rounded),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                            suffixIcon: _search.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: fr ? 'Effacer la recherche' : 'مسح البحث',
                                    onPressed: _search.clear,
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          fr ? 'Filtrer les résultats' : 'تصفية النتائج',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                        ),
                      ),
                      if (_wilayaId != null || _communeId != null || _categoryId != null)
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _wilayaId = null;
                              _communeId = null;
                              _categoryId = null;
                              _communes = [];
                              _artisansFuture = _loadArtisans();
                              _visibleCount = _pageSize;
                              _revision++;
                            });
                          },
                          icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                          label: Text(fr ? 'Effacer' : 'مسح الفلاتر'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _wilayaId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: fr ? 'Wilaya' : 'الولاية',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                    items: [
                      DropdownMenuItem<String>(value: null, child: Text(fr ? 'Toutes les wilayas' : 'كل الولايات')),
                      ...wilayas.asMap().entries.map((entry) {
                        final row = entry.value as Map<String, dynamic>;
                        return DropdownMenuItem<String>(
                          value: row['id']?.toString(),
                          child: Text('${row['code'].toString().padLeft(2, '0')} ${_name(row, fr)}'),
                        );
                      }),
                    ],
                    onChanged: (value) => _applyFilters(wilayaId: value, clearWilaya: value == null),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _communeId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: fr ? 'Commune' : 'البلدية',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                    items: [
                      DropdownMenuItem<String>(value: null, child: Text(fr ? 'Toutes les communes' : 'كل البلديات')),
                      ..._communes.asMap().entries.map((entry) => DropdownMenuItem<String>(value: entry.value['id'].toString(), child: Text('${entry.value['code']} ${_name(entry.value, fr)}'))),
                    ],
                    onChanged: _wilayaId == null ? null : (value) => _applyFilters(communeId: value, clearCommune: value == null),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _categoryId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: fr ? 'Métier' : 'التخصص',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                    items: [
                      DropdownMenuItem<String>(value: null, child: Text(fr ? 'Tous les métiers' : 'كل التخصصات')),
                      ...categories.map((item) {
                        final row = item as Map<String, dynamic>;
                        return DropdownMenuItem<String>(
                          value: row['id']?.toString(),
                          child: Text(_name(row, fr)),
                        );
                      }),
                    ],
                    onChanged: (value) => _applyFilters(categoryId: value, clearCategory: value == null),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(child: Text(fr ? 'Annonces de services' : 'إعلانات الخدمات', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                      IconButton(
                        tooltip: fr ? 'Actualiser' : 'تحديث',
                        onPressed: () => setState(() {
                          _visibleCount = _pageSize;
                          _artisansFuture = _loadArtisans();
                        }),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  FutureBuilder<List<dynamic>>(
                    key: ValueKey(_revision),
                    future: _artisansFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return _MessageState(
                          message: fr ? 'Le chargement des artisans a échoué.' : 'تعذّر تحميل قائمة الحرفيين.',
                          actionLabel: fr ? 'Réessayer' : 'إعادة المحاولة',
                          onAction: () => setState(() => _artisansFuture = _loadArtisans()),
                        );
                      }
                      if (!snapshot.hasData) return const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(child: CircularProgressIndicator()),
                      );
                      final term = _searchTerm;
                      final artisans = snapshot.data!.where((item) {
                        final row = item as Map<String, dynamic>;
                        final profile = row['profiles'] as Map<String, dynamic>?;
                        final category = row['categories'] as Map<String, dynamic>?;
                        final name = normalizeSearchText(profile?['display_name']?.toString() ?? '');
                        final bio = normalizeSearchText(row['bio']?.toString() ?? '');
                        final profession = normalizeSearchText('${category?['name_ar'] ?? ''} ${category?['name_fr'] ?? ''}');
                        final wilaya = row['wilayas'] as Map<String, dynamic>?;
                        final commune = row['communes'] as Map<String, dynamic>?;
                        final location = normalizeSearchText(
                          '${wilaya?['name_ar'] ?? ''} ${wilaya?['name_fr'] ?? ''} '
                          '${commune?['name_ar'] ?? ''} ${commune?['name_fr'] ?? ''}',
                        );
                        final services = (row['artisan_services'] as List<dynamic>? ?? [])
                            .whereType<Map<String, dynamic>>()
                            .where((service) => service['is_active'] == true)
                            .map((service) => normalizeSearchText('${service['title'] ?? ''} ${service['description'] ?? ''}'))
                            .join(' ');
                        return term.isEmpty ||
                            name.contains(term) ||
                            bio.contains(term) ||
                            profession.contains(term) ||
                            location.contains(term) ||
                            services.contains(term);
                      }).toList();
                      if (artisans.isEmpty) {
                        return _MessageState(
                          message: fr
                              ? 'Aucune annonce pour ces critères. Essayez une autre wilaya ou un autre métier.'
                              : 'ما لقيناش إعلانات بهذه المعايير. جرّب ولاية أو تخصصاً آخر.',
                        );
                      }
                      final visibleArtisans = artisans.take(_visibleCount).toList();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              fr
                                  ? 'Showing ${visibleArtisans.length} of ${artisans.length} listings'
                                  : 'عرض ${visibleArtisans.length} من أصل ${artisans.length} إعلان',
                              style: const TextStyle(color: Colors.black54, fontSize: 12),
                            ),
                          ),
                          ...visibleArtisans.map((item) {
                          final row = item as Map<String, dynamic>;
                          final profile = row['profiles'] as Map<String, dynamic>? ?? {};
                          final category = row['categories'] as Map<String, dynamic>?;
                          final wilaya = row['wilayas'] as Map<String, dynamic>?;
                          final commune = row['communes'] as Map<String, dynamic>?;
                          final location = [_name(commune, fr), _name(wilaya, fr)].where((part) => part.isNotEmpty).join('، ');
                          final experience = row['experience_years'];
                          final reviews = (row['reviews'] as List<dynamic>? ?? [])
                              .whereType<Map<String, dynamic>>()
                              .toList();
                          final averageRating = reviews.isEmpty
                              ? null
                              : reviews.fold<double>(0, (sum, review) => sum + ((review['rating'] as num?)?.toDouble() ?? 0)) / reviews.length;
                          return Card(
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const CircleAvatar(
                                        backgroundColor: Color(0xFFEAF1F8),
                                        child: Icon(Icons.handyman_outlined, color: Color(0xFF193A63)),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(profile['display_name']?.toString() ?? (fr ? 'Artisan' : 'حرفي'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                            const SizedBox(height: 3),
                                            Text(_name(category, fr), style: const TextStyle(color: Color(0xFF193A63), fontWeight: FontWeight.w600)),
                                            if (averageRating != null) ...[
                                              const SizedBox(height: 4),
                                              Row(children: [
                                                const Icon(Icons.star_rounded, color: Color(0xFFE0A52B), size: 16),
                                                const SizedBox(width: 3),
                                                Text(
                                                  '${averageRating.toStringAsFixed(1)} · ${reviews.length} ${fr ? 'reviews' : 'تقييم'}',
                                                  style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.w600),
                                                ),
                                              ]),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (row['verified_at'] != null)
                                        Tooltip(
                                          message: fr ? 'Verified artisan' : 'حرفي موثّق',
                                          child: const Icon(Icons.verified_rounded, color: Color(0xFF193A63)),
                                        ),
                                    ],
                                  ),
                                  if (location.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Row(children: [
                                      const Icon(Icons.location_on_outlined, size: 17, color: Colors.grey),
                                      const SizedBox(width: 5),
                                      Expanded(child: Text(location, style: const TextStyle(color: Colors.black54))),
                                    ]),
                                  ],
                                  if (row['bio'] != null && row['bio'].toString().trim().isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Text(row['bio'].toString(), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.45)),
                                  ],
                                  ...((row['artisan_services'] as List<dynamic>? ?? [])
                                      .whereType<Map<String, dynamic>>()
                                      .where((service) => service['is_active'] == true)
                                      .map((service) {
                                    final minimum = service['price_min'];
                                    final maximum = service['price_max'];
                                    final priceLabel = minimum == null && maximum == null
                                        ? (fr ? 'Prix à convenir' : 'السعر حسب الاتفاق')
                                        : minimum != null && maximum != null
                                            ? '${minimum.toString()} - ${maximum.toString()} ${fr ? 'DA' : 'دج'}'
                                            : '${(minimum ?? maximum).toString()} ${fr ? 'DA' : 'دج'}';
                                    return Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(top: 9),
                                      padding: const EdgeInsets.all(11),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0F4F9),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFFDCE6F1)),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(children: [
                                            const Icon(Icons.campaign_outlined, color: Color(0xFF193A63), size: 18),
                                            const SizedBox(width: 7),
                                            Expanded(child: Text(service['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
                                          ]),
                                          if ((service['description']?.toString() ?? '').trim().isNotEmpty) ...[
                                            const SizedBox(height: 5),
                                            Text(service['description'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, height: 1.4)),
                                          ],
                                          const SizedBox(height: 5),
                                          Text(priceLabel, style: const TextStyle(color: Color(0xFF193A63), fontWeight: FontWeight.w700, fontSize: 12)),
                                        ],
                                      ),
                                    );
                                  })),
                                  if (experience != null) ...[
                                    const SizedBox(height: 10),
                                    Text(fr ? '$experience ans d’expérience' : 'خبرة $experience سنوات', style: const TextStyle(color: Colors.black54, fontSize: 12)),
                                  ],
                                  if (_phoneForContact(profile['phone']?.toString()) != null) ...[
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () => _contactArtisan(profile['phone']?.toString(), whatsapp: false),
                                            icon: const Icon(Icons.call_outlined),
                                            label: Text(fr ? 'Call' : 'اتصال'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: FilledButton.icon(
                                            onPressed: () => _contactArtisan(profile['phone']?.toString(), whatsapp: true),
                                            icon: const Icon(Icons.chat_outlined),
                                            label: const Text('WhatsApp'),
                                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2D6EAA)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.icon(
                                      onPressed: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ArtisanDetailsScreen(
                                            artisanId: row['user_id'].toString(),
                                            artisanName: profile['display_name']?.toString() ?? (fr ? 'Artisan' : 'حرفي'),
                                            categoryName: _name(category, fr),
                                            location: location,
                                            artisanPhone: profile['phone']?.toString(),
                                            onLocaleChanged: widget.onLocaleChanged,
                                            isGuest: widget.isGuest,
                                            onRequireSignIn: widget.onRequireSignIn,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(Icons.storefront_outlined),
                                      label: Text(fr ? 'View services and request' : 'عرض الخدمات وطلب خدمة'),
                                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                          if (visibleArtisans.length < artisans.length) ...[
                            const SizedBox(height: 4),
                            OutlinedButton.icon(
                              onPressed: () => setState(() {
                                _visibleCount = (_visibleCount + _pageSize).clamp(0, artisans.length).toInt();
                              }),
                              icon: const Icon(Icons.expand_more_rounded),
                              label: Text(
                                fr ? 'Show more listings' : 'عرض المزيد من الإعلانات',
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 14),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE8E3D8)),
        ),
        child: Column(
          children: [
            const Icon(Icons.search_off_rounded, color: Color(0xFF193A63), size: 34),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(height: 1.5)),
            if (onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel ?? 'إعادة المحاولة')),
            ],
          ],
        ),
      );
}
