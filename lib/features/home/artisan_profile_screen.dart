import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import '../../core/subscription_dates.dart';
import 'artisan_services_screen.dart';
import 'artisan_requests_screen.dart';
import 'artisan_subscription_screen.dart';
import 'notifications_screen.dart';
import 'artisan_portfolio_screen.dart';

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
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _notice;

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
    _unreadCountFuture = _loadUnreadCount();
    _load();
  }

  @override
  void dispose() {
    _bio.dispose();
    _experience.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final userId = _client.auth.currentUser!.id;
      final results = await Future.wait([
        _client.from('categories').select('id,name_ar,name_fr').eq('is_active', true).order('name_ar'),
        _client.from('wilayas').select('id,code,name_ar,name_fr').eq('is_active', true).order('code', ascending: false),
        _client.from('artisan_profiles').select('category_id,bio,experience_years,wilaya_id,commune_id,is_available,trial_started_at,trial_ends_at').eq('user_id', userId).maybeSingle(),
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
      ]);
      final profile = results[2] as Map<String, dynamic>?;
      final activeSubscriptions = results[3] as List;
      final totalRequests = results[4] as int;
      final pendingRequests = results[5] as int;
      final acceptedRequests = results[6] as int;
      final completedRequests = results[7] as int;
      final categories = (results[0] as List).cast<Map<String, dynamic>>();
      final wilayas = (results[1] as List).cast<Map<String, dynamic>>();
      List<Map<String, dynamic>> communes = [];
      final wilayaId = profile?['wilaya_id']?.toString();
      if (wilayaId != null) {
        final rows = await _client.from('communes').select('id,name_ar,name_fr').eq('wilaya_id', wilayaId).eq('is_active', true).order('name_ar', ascending: false);
        communes = rows.cast<Map<String, dynamic>>();
      }
      if (!mounted) return;
      setState(() {
        _categories = categories;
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
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        _loading = false;
        _error = _fr ? 'Impossible de charger votre profil. Vérifiez votre connexion et réessayez.' : 'تعذّر تحميل ملفك المهني. تحقق من الاتصال ثم أعد المحاولة.';
      });
    }
  }

  Future<void> _selectWilaya(String? value) async {
    setState(() {
      _wilayaId = value;
      _communeId = null;
      _communes = [];
      _notice = null;
    });
    if (value == null) return;
    try {
      final rows = await _client.from('communes').select('id,name_ar,name_fr').eq('wilaya_id', value).eq('is_active', true).order('name_ar', ascending: false);
      if (mounted && _wilayaId == value) setState(() => _communes = rows.cast<Map<String, dynamic>>());
    } catch (_) {
      if (mounted) setState(() => _error = _fr ? 'Impossible de charger les communes.' : 'تعذّر تحميل البلديات.');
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
    setState(() { _saving = true; _error = null; _notice = null; });
    try {
      await _client.from('artisan_profiles').upsert({
        'user_id': _client.auth.currentUser!.id,
        'category_id': _categoryId,
        'bio': _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        'experience_years': years,
        'wilaya_id': _wilayaId,
        'commune_id': _communeId,
        'is_available': _available,
      }, onConflict: 'user_id');
      final trial = await _client
          .from('artisan_profiles')
          .select('trial_started_at,trial_ends_at')
          .eq('user_id', _client.auth.currentUser!.id)
          .single();
      if (mounted) {
        setState(() {
          _trialStartedAt = DateTime.tryParse(trial['trial_started_at']?.toString() ?? '');
          _trialEndsAt = DateTime.tryParse(trial['trial_ends_at']?.toString() ?? '');
          _notice = _fr ? 'Profil professionnel enregistré.' : 'تم حفظ ملفك المهني بنجاح.';
        });
        widget.onArtisanActivated?.call();
      }
    } catch (_) {
      if (mounted) setState(() => _error = _fr ? 'Enregistrement impossible. Vérifiez les champs et réessayez.' : 'تعذّر حفظ الملف. تحقق من المعلومات ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
