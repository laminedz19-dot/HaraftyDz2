import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import '../../core/subscription_dates.dart';
import '../../core/widgets/sticky_bottom_action.dart';
import 'artisan_services_screen.dart';
import 'artisan_requests_screen.dart';
import 'artisan_subscription_screen.dart';
import 'notifications_screen.dart';
import 'artisan_portfolio_screen.dart';
import 'artisan_details_screen.dart';
import 'artisan_availability_screen.dart';

class ArtisanProfileScreen extends StatefulWidget {
  const ArtisanProfileScreen({
    super.key,
    required this.displayName,
    required this.onLocaleChanged,
    this.onArtisanActivated,
  });

  final String displayName;
  final ValueChanged<Locale> onLocaleChanged;
  final VoidCallback? onArtisanActivated;

  @override
  State<ArtisanProfileScreen> createState() => _ArtisanProfileScreenState();
}

class _ArtisanProfileScreenState extends State<ArtisanProfileScreen> {
  final _bio = TextEditingController();
  final _experience = TextEditingController();
  final _client = Supabase.instance.client;
  StreamSubscription<AuthState>? _authSubscription;
  int _loadRevision = 0;
  String? _activeUserId;

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _wilayas = [];
  List<Map<String, dynamic>> _communes = [];
  String? _categoryId;
  String? _wilayaId;
  String? _communeId;
  bool _available = true;
  DateTime? _trialStartedAt;
  DateTime? _trialEndsAt;
  DateTime? _paidSubscriptionEndsAt;
  int _totalRequests = 0;
  int _pendingRequests = 0;
  int _acceptedRequests = 0;
  int _completedRequests = 0;
  int _responseRate = 0;
  double _averageRating = 0;
  int _reviewCount = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _notice;
  String? _phone;

  bool get _fr => AppText.isFrench(context);
  late Future<int> _unreadCountFuture;
  String _name(Map<String, dynamic> row) =>
      (row[_fr ? 'name_fr' : 'name_ar'] ?? row['name_ar'] ?? '').toString();

  Future<int> _loadUnreadCount() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return 0;
    final response = await Supabase.instance.client
        .from('notifications')
        .select('id')
        .eq('user_id', user.id)
        .isFilter('read_at', null)
        .count(CountOption.exact);
    return response.count;
  }

  @override
  void initState() {
    super.initState();
    _activeUserId = _client.auth.currentUser?.id;
    _unreadCountFuture = _loadUnreadCount();
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      final nextUserId = state.session?.user.id;
      if (nextUserId == _activeUserId) return;
      _activeUserId = nextUserId;
      _loadRevision++;
      if (!mounted) return;
      setState(() {
        _categories = [];
        _wilayas = [];
        _communes = [];
        _categoryId = null;
        _wilayaId = null;
        _communeId = null;
        _available = true;
        _trialStartedAt = null;
        _trialEndsAt = null;
        _paidSubscriptionEndsAt = null;
        _totalRequests = 0;
        _pendingRequests = 0;
        _acceptedRequests = 0;
        _completedRequests = 0;
        _responseRate = 0;
        _averageRating = 0;
        _reviewCount = 0;
        _phone = null;
        _bio.clear();
        _experience.clear();
        _saving = false;
        _error = null;
        _notice = null;
        _loading = state.session != null;
        _unreadCountFuture = _loadUnreadCount();
      });
      if (state.session != null) _load();
    });
    _load();
  }

  @override
  void dispose() {
    _loadRevision++;
    _authSubscription?.cancel();
    _bio.dispose();
    _experience.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final userId = _client.auth.currentUser?.id;
    final revision = ++_loadRevision;
    if (userId == null) {
      if (mounted) setState(() {
        _loading = false;
        _categories = [];
        _wilayas = [];
        _communes = [];
        _categoryId = null;
        _wilayaId = null;
        _communeId = null;
        _phone = null;
        _trialStartedAt = null;
        _trialEndsAt = null;
        _paidSubscriptionEndsAt = null;
        _totalRequests = 0;
        _pendingRequests = 0;
        _acceptedRequests = 0;
        _completedRequests = 0;
        _responseRate = 0;
        _averageRating = 0;
        _reviewCount = 0;
        _bio.clear();
        _experience.clear();
      });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        _client.from('categories').select('id,name_ar,name_fr').eq('is_active', true).order('name_ar'),
        _client.from('wilayas').select('id,code,name_ar,name_fr').eq('is_active', true).order('code', ascending: true),
        _client.from('artisan_profiles').select('category_id,bio,experience_years,wilaya_id,commune_id,is_available,trial_started_at,trial_ends_at').eq('user_id', userId).maybeSingle(),
        _client.from('profiles').select('phone').eq('id', userId).maybeSingle(),
        _client.from('artisan_subscriptions')
            .select('ends_at')
            .eq('artisan_id', userId)
            .eq('status', 'approved')
            .lte('starts_at', DateTime.now().toUtc().toIso8601String())
            .gt('ends_at', DateTime.now().toUtc().toIso8601String())
            .order('ends_at', ascending: false)
            .limit(1),
        _client.from('service_requests').count(CountOption.exact).eq('artisan_id', userId),
        _client.from('service_requests').count(CountOption.exact).eq('artisan_id', userId).eq('status', 'pending'),
        _client.from('service_requests').count(CountOption.exact).eq('artisan_id', userId).eq('status', 'accepted'),
        _client.from('service_requests').count(CountOption.exact).eq('artisan_id', userId).eq('status', 'completed'),
        _client.from('service_requests')
            .count(CountOption.exact)
            .eq('artisan_id', userId)
            .inFilter('status', ['accepted', 'rejected', 'completed']),
        _client.from('reviews').select('rating').eq('artisan_id', userId),
      ]);
      final profile = results[2] as Map<String, dynamic>?;
      final contact = results[3] as Map<String, dynamic>?;
      final activeSubscriptions = results[4] as List;
      final totalRequests = results[5] as int;
      final pendingRequests = results[6] as int;
      final acceptedRequests = results[7] as int;
      final completedRequests = results[8] as int;
      final respondedRequests = results[9] as int;
      final reviews = (results[10] as List).cast<Map<String, dynamic>>();
      final ratingTotal = reviews.fold<double>(
        0,
        (sum, review) => sum + ((review['rating'] as num?)?.toDouble() ?? 0),
      );
      final averageRating = reviews.isEmpty ? 0.0 : ratingTotal / reviews.length;
      final responseRate = totalRequests == 0
          ? 0
          : ((respondedRequests / totalRequests) * 100).round();
      final categories = (results[0] as List).cast<Map<String, dynamic>>();
      final wilayas = (results[1] as List).cast<Map<String, dynamic>>();
      List<Map<String, dynamic>> communes = [];
      final wilayaId = profile?['wilaya_id']?.toString();
      if (wilayaId != null) {
        final rows = await _client.from('communes').select('id,code,name_ar,name_fr').eq('wilaya_id', wilayaId).eq('is_active', true).order('code', ascending: true);
        communes = rows.cast<Map<String, dynamic>>();
      }
      if (!mounted || revision != _loadRevision || _client.auth.currentUser?.id != userId) return;
      setState(() {
        _categories = categories;
        _phone = contact?['phone']?.toString();
        _wilayas = wilayas;
        _communes = communes;
        _categoryId = profile?['category_id']?.toString();
        _wilayaId = wilayaId;
        _communeId = profile?['commune_id']?.toString();
        _bio.text = profile?['bio']?.toString() ?? '';
        _experience.text = profile?['experience_years']?.toString() ?? '';
        _available = profile?['is_available'] as bool? ?? true;
        _trialStartedAt = DateTime.tryParse(profile?['trial_started_at']?.toString() ?? '');
        _trialEndsAt = DateTime.tryParse(profile?['trial_ends_at']?.toString() ?? '');
        _paidSubscriptionEndsAt = activeSubscriptions.isEmpty
            ? null
            : DateTime.tryParse(activeSubscriptions.first['ends_at']?.toString() ?? '');
        _totalRequests = totalRequests;
        _pendingRequests = pendingRequests;
        _acceptedRequests = acceptedRequests;
        _completedRequests = completedRequests;
        _responseRate = responseRate;
        _averageRating = averageRating;
        _reviewCount = reviews.length;
        _loading = false;
      });
    } catch (_) {
      if (mounted && revision == _loadRevision && _client.auth.currentUser?.id == userId) setState(() {
        _loading = false;
        _error = _fr ? 'Impossible de charger votre profil. Vérifiez votre connexion et réessayez.' : 'تعذّر تحميل ملفك المهني. تحقق من الاتصال ثم أعد المحاولة.';
      });
    }
  }

  Future<void> _openMyPublicProfile() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    final category = _categories.where((row) => row['id'].toString() == _categoryId).toList();
    final wilaya = _wilayas.where((row) => row['id'].toString() == _wilayaId).toList();
    final commune = _communes.where((row) => row['id'].toString() == _communeId).toList();
    final location = [
      if (commune.isNotEmpty) _name(commune.first),
      if (wilaya.isNotEmpty) _name(wilaya.first),
    ].join('، ');
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ArtisanDetailsScreen(
        artisanId: userId,
        artisanName: widget.displayName,
        categoryName: category.isEmpty ? '' : _name(category.first),
        location: location,
        artisanPhone: _phone,
        onLocaleChanged: widget.onLocaleChanged,
      ),
    ));
  }

  Future<void> _selectWilaya(String? value) async {
    setState(() {
      _wilayaId = value;
      _communeId = null;
      _communes = [];
      _notice = null;
    });
    if (value == null) return;
    final userId = _client.auth.currentUser?.id;
    final revision = _loadRevision;
    if (userId == null) return;
    try {
      final rows = await _client.from('communes').select('id,code,name_ar,name_fr').eq('wilaya_id', value).eq('is_active', true).order('code', ascending: true);
      if (mounted && revision == _loadRevision && _client.auth.currentUser?.id == userId && _wilayaId == value) {
        setState(() => _communes = rows.cast<Map<String, dynamic>>());
      }
    } catch (_) {
      if (mounted && revision == _loadRevision && _client.auth.currentUser?.id == userId) {
        setState(() => _error = _fr ? 'Impossible de charger les communes.' : 'تعذّر تحميل البلديات.');
      }
    }
  }

  Future<void> _save() async {
    final years = int.tryParse(_experience.text.trim());
    if (_categoryId == null || _wilayaId == null || _communeId == null) {
      setState(() => _error = _fr ? 'Choisissez votre métier, wilaya et commune.' : 'يرجى اختيار التخصص والولاية والبلدية.');
      return;
    }
    if (_experience.text.trim().isNotEmpty && (years == null || years < 0 || years > 80)) {
      setState(() => _error = _fr ? 'Saisissez une expérience entre 0 et 80 ans.' : 'أدخل خبرة صحيحة بين 0 و80 سنة.');
      return;
    }
    final userId = _client.auth.currentUser?.id;
    if (userId == null || _saving) return;
    setState(() { _saving = true; _error = null; _notice = null; });
    try {
      final editableProfile = {
        'category_id': _categoryId,
        'bio': _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        'experience_years': years,
        'wilaya_id': _wilayaId,
        'commune_id': _communeId,
        'is_available': _available,
      };

      // Do not use upsert here: user_id is intentionally immutable after
      // INSERT by the database column grants. Insert the first profile, then
      // update only editable columns on subsequent saves.
      final existingProfile = await _client
          .from('artisan_profiles')
          .select('user_id')
          .eq('user_id', userId)
          .maybeSingle();

      if (existingProfile == null) {
        await _client.from('artisan_profiles').insert({
          'user_id': userId,
          ...editableProfile,
        });
      } else {
        await _client
            .from('artisan_profiles')
            .update(editableProfile)
            .eq('user_id', userId);
      }
      final trial = await _client
          .from('artisan_profiles')
          .select('trial_started_at,trial_ends_at')
          .eq('user_id', userId)
          .single();
      if (mounted && _client.auth.currentUser?.id == userId) {
        setState(() {
          _trialStartedAt = DateTime.tryParse(trial['trial_started_at']?.toString() ?? '');
          _trialEndsAt = DateTime.tryParse(trial['trial_ends_at']?.toString() ?? '');
          _notice = _fr ? 'Profil professionnel enregistré.' : 'تم حفظ ملفك المهني بنجاح.';
        });
        widget.onArtisanActivated?.call();
      }
    } catch (error) {
      if (mounted && _client.auth.currentUser?.id == userId) {
        setState(() => _error = _fr
            ? 'Enregistrement impossible. Details: $error'
            : 'تعذّر حفظ الملف. تفاصيل الخطأ: $error');
      }
    } finally {
      if (mounted && _client.auth.currentUser?.id == userId) setState(() => _saving = false);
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
          title: Text(fr ? 'Mon profil professionnel' : 'ملفي المهني'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            FutureBuilder<int>(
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
                        decoration: BoxDecoration(
                          color: const Color(0xFFD64545),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.2),
                        ),
                        child: Text(
                          (snapshot.data! > 99 ? '99+' : snapshot.data.toString()),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: fr ? 'Refresh profile and subscription' : 'تحديث الملف والاشتراك',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
            IconButton(
              tooltip: fr ? 'Déconnexion' : 'تسجيل الخروج',
              onPressed: () => _client.auth.signOut(),
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF102744), Color(0xFF193A63)]),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.handyman_outlined, color: Color(0xFFD9A441), size: 38),
                      const SizedBox(height: 12),
                      Text(fr ? 'Bienvenue, ${widget.displayName}' : 'مرحباً، ${widget.displayName}', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(fr ? 'Complétez vos informations pour présenter votre activité aux clients.' : 'أكمل معلوماتك المهنية حتى يتمكن الزبائن من التعرف على خدماتك.', style: const TextStyle(color: Colors.white70, height: 1.5)),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  if (_error != null) _FeedbackBox(message: _error!, isError: true),
                  if (_notice != null) _FeedbackBox(message: _notice!, isError: false),
                  _TrialStatusCard(startedAt: _trialStartedAt, endsAt: _trialEndsAt, paidEndsAt: _paidSubscriptionEndsAt, french: fr),
                  const SizedBox(height: 14),
                  _ArtisanRequestStats(
                    total: _totalRequests,
                    pending: _pendingRequests,
                    accepted: _acceptedRequests,
                    completed: _completedRequests,
                    responseRate: _responseRate,
                    averageRating: _averageRating,
                    reviewCount: _reviewCount,
                    french: fr,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ArtisanSubscriptionScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.workspace_premium_outlined),
                      label: Text(fr ? 'Subscription and activation' : 'الاشتراك والتفعيل'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _categoryId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: fr ? 'Métier / spécialité *' : 'المهنة / التخصص *', border: const OutlineInputBorder()),
                    items: _categories.map((row) => DropdownMenuItem(value: row['id'].toString(), child: Text(_name(row)))).toList(),
                    onChanged: (value) => setState(() { _categoryId = value; _error = null; }),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _wilayaId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: fr ? 'Wilaya *' : 'الولاية *', border: const OutlineInputBorder()),
                    items: _wilayas.asMap().entries.map((entry) => DropdownMenuItem(value: entry.value['id'].toString(), child: Text('${entry.value['code'].toString().padLeft(2, '0')} ${_name(entry.value)}'))).toList(),
                    onChanged: _selectWilaya,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _communeId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: fr ? 'Commune *' : 'البلدية *', border: const OutlineInputBorder()),
                    items: _communes.asMap().entries.map((entry) => DropdownMenuItem(value: entry.value['id'].toString(), child: Text('${entry.value['code']} ${_name(entry.value)}'))).toList(),
                    onChanged: _wilayaId == null ? null : (value) => setState(() { _communeId = value; _error = null; }),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _experience,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: fr ? 'Années d’expérience' : 'سنوات الخبرة', border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _bio,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 600,
                    decoration: InputDecoration(labelText: fr ? 'Présentation de votre activité' : 'نبذة عن نشاطك المهني', hintText: fr ? 'Décrivez vos compétences et vos services...' : 'عرّف بمهاراتك والخدمات التي تقدمها...', alignLabelWithHint: true, border: const OutlineInputBorder()),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _available,
                    activeColor: const Color(0xFF193A63),
                    title: Text(fr ? 'Disponible pour de nouvelles demandes' : 'متاح لاستقبال طلبات جديدة'),
                    onChanged: (value) => setState(() => _available = value),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const ArtisanAvailabilityScreen(),
                    )),
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(fr ? 'Manage weekly availability' : 'إدارة أوقات العمل والمواعيد'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ArtisanServicesScreen(onLocaleChanged: widget.onLocaleChanged),
                    )),
                    icon: const Icon(Icons.home_repair_service_outlined),
                    label: Text(fr ? 'Gérer mes services' : 'إدارة خدماتي'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ArtisanRequestsScreen(onLocaleChanged: widget.onLocaleChanged),
                    )),
                    icon: const Icon(Icons.inbox_outlined),
                    label: Text(fr ? 'Demandes reçues' : 'الطلبات الواردة'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _openMyPublicProfile,
                    icon: const Icon(Icons.person_outline_rounded),
                    label: Text(fr ? 'View my public profile' : 'ملفي'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ArtisanPortfolioScreen(onLocaleChanged: widget.onLocaleChanged),
                    )),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(fr ? 'Gérer mon portfolio' : 'إدارة معرض أعمالي'),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
        bottomNavigationBar: _loading
            ? null
            : StickyBottomAction(
                label: fr ? 'Enregistrer le profil' : 'حفظ الملف المهني',
                icon: Icons.save_outlined,
                loading: _saving,
                onPressed: _save,
              ),
      ),
    );
  }
}

class _TrialStatusCard extends StatelessWidget {
  const _TrialStatusCard({
    required this.startedAt,
    required this.endsAt,
    required this.paidEndsAt,
    required this.french,
  });

  final DateTime? startedAt;
  final DateTime? endsAt;
  final DateTime? paidEndsAt;
  final bool french;

  String _date(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final paidActive = paidEndsAt != null && paidEndsAt!.isAfter(now);
    final active = endsAt != null && endsAt!.isAfter(now);
    final started = startedAt != null;
    final remainingDays = trialRemainingDays(endsAt, now);
    final title = paidActive
        ? (french ? 'Abonnement actif' : 'اشتراك مدفوع نشط')
        : !started
            ? (french ? 'Essai gratuit de 7 jours' : 'فترة تجريبية مجانية لمدة 7 أيام')
            : active
            ? (french ? 'Période d’essai active' : 'الفترة التجريبية مفعّلة')
            : (french ? 'Période d’essai terminée' : 'انتهت الفترة التجريبية');
    final detail = paidActive
        ? (french
            ? 'Votre abonnement est actif jusqu’au ${_date(paidEndsAt!)}.'
            : 'اشتراكك مفعّل إلى غاية: ${_date(paidEndsAt!)}.')
        : !started
            ? (french
                ? 'Elle commence automatiquement à la création de votre profil professionnel.'
                : 'تبدأ تلقائياً عند إنشاء ملفك المهني لأول مرة.')
            : active
            ? (french
                ? 'Il vous reste $remainingDays jour(s). Fin : ${_date(endsAt!)}.'
                : 'باقي لك $remainingDays يوم. تنتهي في: ${_date(endsAt!)}.')
            : (french
                ? 'Activez un abonnement pour retrouver votre visibilité auprès des clients.'
                : 'فعّل اشتراكاً مدفوعاً لاستعادة ظهورك أمام الزبائن.');
    final color = paidActive
        ? const Color(0xFF193A63)
        : !started
            ? const Color(0xFF193A63)
            : active
            ? const Color(0xFF193A63)
            : const Color(0xFF9D4B16);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            paidActive || active || !started ? Icons.workspace_premium_outlined : Icons.lock_clock_outlined,
            color: color,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 5),
                Text(detail, style: const TextStyle(height: 1.5, color: Colors.black54)),
                if (!paidActive && started && endsAt != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    french ? 'Début : ${_date(startedAt!)}' : 'تاريخ البداية: ${_date(startedAt!)}',
                    style: const TextStyle(fontSize: 12, color: Colors.black45),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedbackBox extends StatelessWidget {
  const _FeedbackBox({required this.message, required this.isError});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: isError ? const Color(0xFFFFE8E5) : const Color(0xFFEAF1F8),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(message, textAlign: TextAlign.center, style: TextStyle(color: isError ? const Color(0xFF9D2820) : const Color(0xFF193A63))),
  );
}

class _ArtisanRequestStats extends StatelessWidget {
  const _ArtisanRequestStats({
    required this.total,
    required this.pending,
    required this.accepted,
    required this.completed,
    required this.responseRate,
    required this.averageRating,
    required this.reviewCount,
    required this.french,
  });

  final int total;
  final int pending;
  final int accepted;
  final int completed;
  final int responseRate;
  final double averageRating;
  final int reviewCount;
  final bool french;

  @override
  Widget build(BuildContext context) {
    final items = [
      (french ? 'Total requests' : 'إجمالي الطلبات', total, Icons.assignment_outlined),
      (french ? 'Pending' : 'قيد الانتظار', pending, Icons.hourglass_top_rounded),
      (french ? 'Accepted' : 'مقبولة', accepted, Icons.check_circle_outline),
      (french ? 'Completed' : 'مكتملة', completed, Icons.task_alt_rounded),
      (french ? 'Response rate' : 'نسبة الرد', responseRate, Icons.reply_all_rounded),
      (french ? 'Reviews · $reviewCount' : 'التقييمات · $reviewCount', averageRating, Icons.star_outline_rounded),
    ];
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.black.withValues(alpha: 0.07)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              french ? 'Performance overview' : 'ملخص الأداء',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 6,
              childAspectRatio: 1.05,
              children: items.map((item) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.$3, color: const Color(0xFF193A63), size: 20),
                  const SizedBox(height: 5),
                  Text(
                    item.$2 is double
                        ? (item.$2 as double).toStringAsFixed(1)
                        : item.$2.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.$1,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                  ),
                ],
              )).toList(),
            ),
            const SizedBox(height: 4),
            Text(
              french
                  ? 'Response rate is calculated from accepted, rejected and completed requests.'
                  : 'تُحسب نسبة الرد من الطلبات المقبولة والمرفوضة والمكتملة.',
              style: const TextStyle(fontSize: 10, color: Colors.black45),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
