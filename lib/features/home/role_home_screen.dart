import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import 'admin_reports_screen.dart';
import 'admin_operations_screen.dart';
import 'notifications_screen.dart';

class RoleHomeScreen extends StatefulWidget {
  const RoleHomeScreen({
    super.key,
    required this.role,
    required this.displayName,
    required this.onLocaleChanged,
  });

  final String role;
  final String displayName;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<RoleHomeScreen> createState() => _RoleHomeScreenState();
}

class _RoleHomeScreenState extends State<RoleHomeScreen> {
  late Future<Map<String, int>> _overview;
  late Future<int> _unreadCountFuture;
  RealtimeChannel? _notificationChannel;
  StreamSubscription<AuthState>? _authSubscription;
  String? _sessionUserId;
  int _sessionRevision = 0;

  bool get _fr => AppText.isFrench(context);
  bool get _isAdmin => widget.role == 'admin';

  Future<int> _loadUnreadCount([String? userId]) async {
    final expectedUserId = userId ?? Supabase.instance.client.auth.currentUser?.id;
    if (expectedUserId == null) return 0;
    final response = await Supabase.instance.client
        .from('notifications')
        .select('id')
        .eq('user_id', expectedUserId)
        .isFilter('read_at', null)
        .count(CountOption.exact);
    if (!mounted ||
        Supabase.instance.client.auth.currentUser?.id != expectedUserId ||
        _sessionUserId != expectedUserId) return 0;
    return response.count;
  }

  void _subscribeToUnreadNotifications(String? userId) {
    if (userId == null || !mounted) return;
    final client = Supabase.instance.client;
    final channel = client
        .channel('home-notifications-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => _refreshUnreadCount(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (_) => _refreshUnreadCount(),
        )
        .subscribe();
    _notificationChannel = channel;
  }

  Future<void> _refreshUnreadCount() async {
    final userId = _sessionUserId;
    if (userId == null) return;
    final revision = _sessionRevision;
    try {
      final count = await _loadUnreadCount(userId);
      if (mounted && revision == _sessionRevision && _sessionUserId == userId &&
          Supabase.instance.client.auth.currentUser?.id == userId) {
        setState(() => _unreadCountFuture = Future.value(count));
      }
    } catch (_) {
      // Preserve the last known count when a transient refresh fails.
    }
  }

  @override
  void initState() {
    super.initState();
    _sessionUserId = Supabase.instance.client.auth.currentUser?.id;
    _unreadCountFuture = _loadUnreadCount(_sessionUserId);
    _overview = _loadOverview(_sessionUserId);
    _subscribeToUnreadNotifications(_sessionUserId);
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((state) {
      final nextUserId = state.session?.user.id;
      if (nextUserId == _sessionUserId) return;
      _sessionUserId = nextUserId;
      _sessionRevision++;
      final oldChannel = _notificationChannel;
      _notificationChannel = null;
      if (oldChannel != null) Supabase.instance.client.removeChannel(oldChannel);
      if (!mounted) return;
      setState(() {
        _unreadCountFuture = _loadUnreadCount(nextUserId);
        _overview = _loadOverview(nextUserId);
      });
      _subscribeToUnreadNotifications(nextUserId);
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    final channel = _notificationChannel;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
    super.dispose();
  }

  Future<Map<String, int>> _loadOverview([String? userId]) async {
    final expectedUserId = userId ?? Supabase.instance.client.auth.currentUser?.id;
    final revision = _sessionRevision;
    if (!_isAdmin || expectedUserId == null ||
        Supabase.instance.client.auth.currentUser?.id != expectedUserId) return const {};
    final db = Supabase.instance.client;
    final results = await Future.wait([
      db.from('profiles').select('id'),
      db.from('artisan_profiles').select('user_id'),
      db.from('artisan_subscriptions').select('id').eq('status', 'pending_review'),
      db.from('artisan_verification_requests').select('id').eq('status', 'pending'),
      db.from('reports').select('id').inFilter('status', ['open', 'under_review']),
      db.from('account_deletion_requests').select('id').eq('status', 'requested'),
      db.from('artisan_profiles').select('user_id').not('trial_started_at', 'is', null).gt('trial_ends_at', DateTime.now().toUtc().toIso8601String()),
      db.from('artisan_profiles').select('user_id').not('trial_started_at', 'is', null).lt('trial_ends_at', DateTime.now().toUtc().toIso8601String()),
      db.from('service_requests').select('id'),
      db.from('service_requests').select('id').eq('status', 'completed'),
      db.from('reviews').select('id'),
      db.from('artisan_subscriptions')
          .select('id')
          .eq('status', 'approved')
          .lte('starts_at', DateTime.now().toUtc().toIso8601String())
          .gt('ends_at', DateTime.now().toUtc().toIso8601String()),
    ]);
    if (!mounted || revision != _sessionRevision ||
        _sessionUserId != expectedUserId ||
        db.auth.currentUser?.id != expectedUserId) return const {};
    return {
      'users': (results[0] as List).length,
      'artisans': (results[1] as List).length,
      'subscriptions': (results[2] as List).length,
      'verification': (results[3] as List).length,
      'reports': (results[4] as List).length,
      'deletions': (results[5] as List).length,
      'activeTrials': (results[6] as List).length,
      'expiredTrials': (results[7] as List).length,
      'serviceRequests': (results[8] as List).length,
      'completedRequests': (results[9] as List).length,
      'reviews': (results[10] as List).length,
      'activePaidSubscriptions': (results[11] as List).length,
    };
  }

  String _title() => switch (widget.role) {
        'admin' => _fr ? 'Administration' : 'فضاء المشرف',
        'moderator' => _fr ? 'Modération' : 'فضاء المراقب',
        _ => _fr ? 'Espace utilisateur' : 'فضاء المستخدم',
      };

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: const Text('حرفتي DZ'),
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
                      if (mounted) setState(() => _unreadCountFuture = _loadUnreadCount(_sessionUserId));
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
            PopupMenuButton<int>(
              tooltip: fr ? 'Menu' : 'القائمة',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (value) {
                if (value == 1) {
                  widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr'));
                } else if (value == 2) {
                  Supabase.instance.client.auth.signOut();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<int>(
                  value: 1,
                  child: Row(
                    children: [
                      const Icon(Icons.language_rounded, size: 20),
                      const SizedBox(width: 12),
                      Text(fr ? 'Changer la langue · العربية' : 'تغيير اللغة · Français'),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem<int>(
                  value: 2,
                  child: Row(
                    children: [
                      const Icon(Icons.logout_rounded, size: 20, color: Color(0xFFB3261E)),
                      const SizedBox(width: 12),
                      Text(
                        fr ? 'Déconnexion' : 'تسجيل الخروج',
                        style: const TextStyle(color: Color(0xFFB3261E)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            setState(() => _overview = _loadOverview(_sessionUserId));
            await _overview;
          },
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF102744), Color(0xFF193A63)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _isAdmin ? Icons.admin_panel_settings_outlined : Icons.fact_check_outlined,
                      color: const Color(0xFFD9A441),
                      size: 42,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _title(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.displayName,
                      style: const TextStyle(
                        color: Color(0xFFD9A441),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isAdmin
                          ? (fr ? 'Vue générale de la plateforme et des dossiers nécessitant votre attention.' : 'نظرة عامة على المنصة والملفات التي تحتاج إلى متابعتك.')
                          : (fr ? 'Votre compte de modération est reconnu. Les outils seront activés selon les autorisations définies.' : 'تم التعرف على حساب المراقبة. ستظهر أدوات المراجعة عند تفعيل صلاحياتها.'),
                      style: const TextStyle(color: Colors.white, height: 1.6),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              if (_isAdmin) ...[
                Text(
                  fr ? 'Vue générale' : 'ملخص المنصة',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                FutureBuilder<Map<String, int>>(
                  future: _overview,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return _InfoCard(
                        icon: Icons.cloud_off_outlined,
                        title: fr ? 'Données indisponibles' : 'تعذّر تحميل الإحصائيات',
                        value: fr ? 'Vérifiez vos autorisations et réessayez.' : 'تحقق من الصلاحيات والاتصال ثم اسحب للتحديث.',
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(30),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final data = snapshot.data!;
                    return GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.42,
                      children: [
                        _StatCard(icon: Icons.people_outline, label: fr ? 'Utilisateurs' : 'المستخدمون', value: data['users']!),
                        _StatCard(icon: Icons.handyman_outlined, label: fr ? 'Artisans' : 'الحرفيون', value: data['artisans']!),
                        _StatCard(icon: Icons.hourglass_bottom_rounded, label: fr ? 'Active trials' : 'فترات تجريبية نشطة', value: data['activeTrials']!),
                        _StatCard(icon: Icons.hourglass_disabled_rounded, label: fr ? 'Expired trials' : 'فترات تجريبية منتهية', value: data['expiredTrials']!),
                        _StatCard(icon: Icons.receipt_long_outlined, label: fr ? 'Abonnements à vérifier' : 'اشتراكات تنتظر المراجعة', value: data['subscriptions']!),
                        _StatCard(icon: Icons.verified_user_outlined, label: fr ? 'Vérifications en attente' : 'طلبات توثيق معلقة', value: data['verification']!),
                        _StatCard(icon: Icons.flag_outlined, label: fr ? 'Signalements ouverts' : 'بلاغات مفتوحة', value: data['reports']!),
                        _StatCard(icon: Icons.person_remove_outlined, label: fr ? 'Suppressions demandées' : 'طلبات حذف الحساب', value: data['deletions']!),
                        _StatCard(icon: Icons.assignment_outlined, label: fr ? 'Service requests' : 'طلبات الخدمات', value: data['serviceRequests']!),
                        _StatCard(icon: Icons.task_alt_rounded, label: fr ? 'Completed services' : 'خدمات مكتملة', value: data['completedRequests']!),
                        _StatCard(icon: Icons.star_outline_rounded, label: fr ? 'Customer reviews' : 'تقييمات الزبائن', value: data['reviews']!),
                        _StatCard(icon: Icons.workspace_premium_outlined, label: fr ? 'Active paid subscriptions' : 'اشتراكات مدفوعة نشطة', value: data['activePaidSubscriptions']!),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  fr
                      ? 'Les indicateurs sont consultés en lecture seule. Aucune demande ni aucun compte n’est modifié depuis ce tableau.'
                      : 'هذه المؤشرات للعرض فقط؛ لا يتم تعديل الطلبات أو الحسابات من هذه اللوحة.',
                  style: const TextStyle(color: Colors.black54, height: 1.5),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AdminReportsScreen()),
                    ),
                    icon: const Icon(Icons.flag_outlined),
                    label: Text(fr ? 'Gérer les signalements' : 'مراجعة البلاغات وإدارتها'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF193A63),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AdminOperationsScreen(
                          onLocaleChanged: widget.onLocaleChanged,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.admin_panel_settings_outlined),
                    label: Text(fr
                        ? 'Subscriptions, plans, payments and requests'
                        : 'إدارة الاشتراكات والخطط وطرق الدفع والطلبات'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF193A63),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ] else ...[
                _InfoCard(
                  icon: Icons.shield_outlined,
                  title: fr ? 'Accès de modération' : 'صلاحيات المراقبة',
                  value: fr
                      ? 'Les données sensibles restent réservées aux administrateurs. Contactez l’administrateur pour les tâches qui nécessitent un accès supplémentaire.'
                      : 'تبقى البيانات الحساسة مخصصة للمشرف. تُفعّل مهام المراقبة بعد تحديد الصلاحيات المناسبة.',
                ),
              ],
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => setState(() => _overview = _loadOverview()),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(fr ? 'Actualiser' : 'تحديث البيانات'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: const [
            BoxShadow(color: Color(0x080F2744), blurRadius: 14, offset: Offset(0, 5)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF193A63).withValues(alpha: .08),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: const Color(0xFF193A63), size: 22),
            ),
            Text(
              value.toString(),
              style: const TextStyle(fontSize: 27, height: 1, fontWeight: FontWeight.w800, color: Color(0xFF193A63)),
            ),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, height: 1.35, fontWeight: FontWeight.w600, color: Color(0xFF536274)),
            ),
          ],
        ),
      );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFDCE3ED)),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF193A63), size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  if (value.isNotEmpty) Text(value, style: const TextStyle(height: 1.5, color: Colors.black54)),
                ],
              ),
            ),
          ],
        ),
      );
}
