import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_text.dart';
import '../../core/subscription_dates.dart';

class AdminOperationsScreen extends StatefulWidget {
  const AdminOperationsScreen({super.key, required this.onLocaleChanged});

  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<AdminOperationsScreen> createState() => _AdminOperationsScreenState();
}

class _AdminOperationsScreenState extends State<AdminOperationsScreen>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  late Future<List<dynamic>> _subscriptionsFuture;
  late Future<List<dynamic>> _deletionsFuture;
  late Future<List<dynamic>> _verificationFuture;
  late Future<List<dynamic>> _plansFuture;
  late Future<List<dynamic>> _paymentMethodsFuture;
  late final TabController _tabs;
  String? _updatingId;
  int _sessionRevision = 0;
  String? _activeUserId;
  late final StreamSubscription<AuthState> _authSubscription;

  bool get _fr => AppText.isFrench(context);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
    _activeUserId = _client.auth.currentUser?.id;
    _refresh();
    _authSubscription = _client.auth.onAuthStateChange.listen((data) {
      final nextUserId = data.session?.user.id;
      if (nextUserId == _activeUserId) return;
      _activeUserId = nextUserId;
      _sessionRevision++;
      if (!mounted) return;
      setState(() {
        _updatingId = null;
        if (nextUserId == null) {
          _subscriptionsFuture = Future.value(<dynamic>[]);
          _deletionsFuture = Future.value(<dynamic>[]);
          _verificationFuture = Future.value(<dynamic>[]);
          _plansFuture = Future.value(<dynamic>[]);
          _paymentMethodsFuture = Future.value(<dynamic>[]);
        } else {
          _refresh();
        }
      });
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    _tabs.dispose();
    super.dispose();
  }

  Future<List<dynamic>> _loadSubscriptions() async => await _client
      .from('artisan_subscriptions')
      .select('id,artisan_id,plan_id,duration_months,price_dzd,transaction_number,payment_method,receipt_path,status,rejection_reason,created_at,subscription_plans(name_ar,name_fr)')
      .order('created_at', ascending: false)
      .limit(100);

  Future<List<dynamic>> _loadDeletions() async => await _client
      .from('account_deletion_requests')
      .select('id,user_id,reason,status,admin_note,created_at')
      .order('created_at', ascending: false)
      .limit(100);

  Future<List<dynamic>> _loadVerifications() async => await _client
      .from('artisan_verification_requests')
      .select('id,artisan_id,status,documents,reviewer_note,created_at')
      .order('created_at', ascending: false)
      .limit(100);

  Future<List<dynamic>> _loadPlans() async => await _client
      .from('subscription_plans')
      .select('id,code,name_ar,name_fr,duration_months,price_dzd,is_active')
      .order('duration_months');

  Future<List<dynamic>> _loadPaymentMethods() async => await _client
      .from('payment_methods')
      .select('id,code,name_ar,name_fr,account_holder,account_identifier,instructions_ar,instructions_fr,is_enabled')
      .order('code');

  void _refresh() {
    _subscriptionsFuture = _loadSubscriptions();
    _deletionsFuture = _loadDeletions();
    _verificationFuture = _loadVerifications();
    _plansFuture = _loadPlans();
    _paymentMethodsFuture = _loadPaymentMethods();
  }

  Future<String?> _askText({
    required String title,
    required String label,
    required String confirm,
    bool required = false,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_fr ? 'Cancel' : 'إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (required && value.isEmpty) return;
              Navigator.pop(dialogContext, value);
            },
            child: Text(confirm),
          ),
        ],
      ),
    );
    controller.dispose();
    if (required && (result == null || result.trim().isEmpty)) return null;
    return result;
  }

  Future<void> _openReceipt(Map<String, dynamic> row) async {
    final sessionUserId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (sessionUserId == null) return;
    final path = row['receipt_path']?.toString().trim() ?? '';
    if (path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_fr ? 'Receipt file is unavailable.' : 'ملف وصل الدفع غير متاح.'),
      ));
      return;
    }
    try {
      final url = await _client.storage
          .from('subscription-receipts')
          .createSignedUrl(path, 300);
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw StateError('Unable to open receipt.');
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to open the payment receipt.' : 'تعذّر فتح وصل الدفع. تحقق من صلاحيات الوصول.'),
        ));
      }
    }
  }

  Future<void> _configurePlan(Map<String, dynamic> plan) async {
    final sessionUserId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (sessionUserId == null) return;
    final controller = TextEditingController(
      text: plan['price_dzd']?.toString() ?? '',
    );
    var active = plan['is_active'] == true;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => AlertDialog(
          title: Text(_fr ? 'Configure subscription plan' : 'إعداد خطة الاشتراك'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _fr ? plan['name_fr'].toString() : plan['name_ar'].toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: _fr ? 'Price in DZD' : 'السعر بالدينار الجزائري',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: active,
                title: Text(_fr ? 'Make this plan available' : 'تفعيل هذه الخطة'),
                onChanged: (value) => refreshDialog(() => active = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_fr ? 'Cancel' : 'إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final price = double.tryParse(controller.text.trim().replaceAll(',', '.'));
                if (active && (price == null || price <= 0)) return;
                if (controller.text.trim().isNotEmpty && (price == null || price < 0)) return;
                Navigator.pop(dialogContext, true);
              },
              child: Text(_fr ? 'Save' : 'حفظ'),
            ),
          ],
        ),
      ),
    );
    final price = double.tryParse(controller.text.trim().replaceAll(',', '.'));
    controller.dispose();
    if (result != true || !mounted ||
        _client.auth.currentUser?.id != sessionUserId ||
        sessionRevision != _sessionRevision) return;
    final id = plan['id'].toString();
    setState(() => _updatingId = id);
    try {
      final updated = await _client
          .from('subscription_plans')
          .update({
            'price_dzd': price,
            'is_active': active,
            'updated_by': sessionUserId,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .select('id');
      if (updated.isEmpty) throw StateError('Plan was not updated.');
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        setState(() => _plansFuture = _loadPlans());
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Subscription plan updated.' : 'تم تحديث خطة الاشتراك.'),
        ));
      }
    } catch (_) {
      if (mounted &&
          _client.auth.currentUser?.id == sessionUserId &&
          sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to update this plan.' : 'تعذّر تحديث الخطة. تحقق من الصلاحيات والسعر.'),
        ));
      }
    } finally {
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) setState(() => _updatingId = null);
    }
  }

  Future<void> _configurePaymentMethod(Map<String, dynamic> method) async {
    final sessionUserId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (sessionUserId == null) return;
    final holder = TextEditingController(text: method['account_holder']?.toString() ?? '');
    final identifier = TextEditingController(text: method['account_identifier']?.toString() ?? '');
    final instructionsAr = TextEditingController(text: method['instructions_ar']?.toString() ?? '');
    final instructionsFr = TextEditingController(text: method['instructions_fr']?.toString() ?? '');
    var enabled = method['is_enabled'] == true;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => AlertDialog(
          title: Text(_fr ? 'Configure payment method' : 'إعداد طريقة الدفع'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_fr ? method['name_fr'].toString() : method['name_ar'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextField(controller: holder, decoration: InputDecoration(
                  labelText: _fr ? 'Account holder' : 'اسم صاحب الحساب',
                  border: const OutlineInputBorder(),
                )),
                const SizedBox(height: 10),
                TextField(controller: identifier, decoration: InputDecoration(
                  labelText: _fr ? 'Account number / identifier' : 'رقم الحساب أو المعرّف',
                  border: const OutlineInputBorder(),
                )),
                const SizedBox(height: 10),
                TextField(controller: instructionsAr, minLines: 2, maxLines: 4, decoration: const InputDecoration(
                  labelText: 'تعليمات الدفع بالعربية',
                  border: OutlineInputBorder(),
                )),
                const SizedBox(height: 10),
                TextField(controller: instructionsFr, minLines: 2, maxLines: 4, decoration: const InputDecoration(
                  labelText: 'Instructions de paiement en français',
                  border: OutlineInputBorder(),
                )),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: enabled,
                  title: Text(_fr ? 'Enable this payment method' : 'تفعيل طريقة الدفع'),
                  onChanged: (value) => refreshDialog(() => enabled = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_fr ? 'Cancel' : 'إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (enabled &&
                    (holder.text.trim().isEmpty ||
                     identifier.text.trim().isEmpty ||
                     instructionsAr.text.trim().isEmpty ||
                     instructionsFr.text.trim().isEmpty)) {
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text(_fr ? 'Save' : 'حفظ'),
            ),
          ],
        ),
      ),
    );

    final values = {
      'account_holder': holder.text.trim(),
      'account_identifier': identifier.text.trim(),
      'instructions_ar': instructionsAr.text.trim(),
      'instructions_fr': instructionsFr.text.trim(),
      'is_enabled': enabled,
    };
    holder.dispose();
    identifier.dispose();
    instructionsAr.dispose();
    instructionsFr.dispose();
    if (result != true || !mounted || _client.auth.currentUser?.id != sessionUserId || sessionRevision != _sessionRevision) return;

    final id = method['id'].toString();
    setState(() => _updatingId = id);
    try {
      final updated = await _client
          .from('payment_methods')
          .update({
            ...values,
            'updated_by': sessionUserId,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .select('id');
      if (updated.isEmpty) throw StateError('Payment method was not updated.');
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        setState(() => _paymentMethodsFuture = _loadPaymentMethods());
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Payment method updated.' : 'تم تحديث طريقة الدفع.'),
        ));
      }
    } catch (_) {
      if (mounted &&
          _client.auth.currentUser?.id == sessionUserId &&
          sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to update this payment method.' : 'تعذّر تحديث طريقة الدفع. تحقق من الصلاحيات.'),
        ));
      }
    } finally {
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) setState(() => _updatingId = null);
    }
  }

  Future<void> _reviewSubscription(
    Map<String, dynamic> row, {
    required bool approve,
  }) async {
    final sessionUserId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (sessionUserId == null) return;
    final id = row['id'].toString();
    String? reason;
    if (!approve) {
      reason = await _askText(
        title: _fr ? 'Reject subscription' : 'رفض الاشتراك',
        label: _fr ? 'Reason for rejection (required)' : 'سبب الرفض (إجباري)',
        confirm: _fr ? 'Reject' : 'تأكيد الرفض',
        required: true,
      );
      if (reason == null || !mounted || _client.auth.currentUser?.id != sessionUserId || sessionRevision != _sessionRevision) return;
    }
    setState(() => _updatingId = id);
    try {
      final now = DateTime.now().toUtc();
      DateTime? latestActiveEnd;
      if (approve) {
        final existing = await _client
            .from('artisan_subscriptions')
            .select('ends_at')
            .eq('artisan_id', row['artisan_id'])
            .eq('status', 'approved')
            .gt('ends_at', now.toIso8601String())
            .order('ends_at', ascending: false)
            .limit(1);
        if (existing.isNotEmpty) {
          latestActiveEnd = DateTime.tryParse(
            existing.first['ends_at']?.toString() ?? '',
          );
        }
      }
      if (!mounted || _client.auth.currentUser?.id != sessionUserId || sessionRevision != _sessionRevision) return;
      final subscriptionStart = subscriptionStartAfterCurrent(
        now,
        latestActiveEnd: latestActiveEnd,
      );
      final changes = <String, dynamic>{
        'status': approve ? 'approved' : 'rejected',
        'reviewed_by': sessionUserId,
        'reviewed_at': now.toIso8601String(),
        if (approve) ...{
          'starts_at': subscriptionStart.toIso8601String(),
          'ends_at': addMonthsClamped(
            subscriptionStart,
            (row['duration_months'] as num?)?.toInt() ?? 1,
          ).toIso8601String(),
          'rejection_reason': null,
        },
        if (!approve) ...{
          'rejection_reason': reason,
          'starts_at': null,
          'ends_at': null,
        },
      };
      final result = await _client
          .from('artisan_subscriptions')
          .update(changes)
          .eq('id', id)
          .eq('status', 'pending_review')
          .select('id');
      if (result.isEmpty) throw StateError('Subscription was already reviewed.');
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(approve
              ? (_fr ? 'Subscription approved.' : 'تمت الموافقة على الاشتراك.')
              : (_fr ? 'Subscription rejected.' : 'تم رفض الاشتراك.')),
        ));
        setState(_refresh);
      }
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to review this subscription.' : 'تعذّرت مراجعة الاشتراك. تحقق من الصلاحيات وحالة الطلب.'),
        ));
      }
    } finally {
      if (mounted &&
          _client.auth.currentUser?.id == sessionUserId &&
          sessionRevision == _sessionRevision) {
        setState(() => _updatingId = null);
      }
    }
  }

  Future<void> _reviewDeletion(
    Map<String, dynamic> row, {
    required bool approve,
  }) async {
    final sessionUserId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (sessionUserId == null) return;
    final id = row['id'].toString();
    final note = await _askText(
      title: approve
          ? (_fr ? 'Approve deletion request' : 'الموافقة على طلب الحذف')
          : (_fr ? 'Reject deletion request' : 'رفض طلب الحذف'),
      label: _fr ? 'Administrator note (optional)' : 'ملاحظة المشرف (اختيارية)',
      confirm: _fr ? 'Save decision' : 'حفظ القرار',
    );
    if (note == null || !mounted ||
        _client.auth.currentUser?.id != sessionUserId ||
        sessionRevision != _sessionRevision) return;
    setState(() => _updatingId = id);
    try {
      final result = await _client
          .from('account_deletion_requests')
          .update({
            'status': approve ? 'approved' : 'rejected',
            'admin_note': note.isEmpty ? null : note,
          })
          .eq('id', id)
          .eq('status', 'requested')
          .select('id');
      if (result.isEmpty) throw StateError('Deletion request was already reviewed.');
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(approve
              ? (_fr ? 'Request approved for processing.' : 'تمت الموافقة على الطلب لإحالته للمعالجة.')
              : (_fr ? 'Request rejected.' : 'تم رفض طلب الحذف.')),
        ));
        setState(_refresh);
      }
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to update this request.' : 'تعذّر تحديث الطلب. تحقق من الصلاحيات وحالة الطلب.'),
        ));
      }
    } finally {
      if (mounted &&
          _client.auth.currentUser?.id == sessionUserId &&
          sessionRevision == _sessionRevision) {
        setState(() => _updatingId = null);
      }
    }
  }

  Future<void> _reviewVerification(
    Map<String, dynamic> row, {
    required bool approve,
  }) async {
    final sessionUserId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (sessionUserId == null) return;
    final id = row['id'].toString();
    final note = await _askText(
      title: approve
          ? (_fr ? 'Approve verification request' : 'الموافقة على طلب التوثيق')
          : (_fr ? 'Reject verification request' : 'رفض طلب التوثيق'),
      label: approve
          ? (_fr ? 'Reviewer note (optional)' : 'ملاحظة المراجعة (اختيارية)')
          : (_fr ? 'Reason for rejection (required)' : 'سبب الرفض (إجباري)'),
      confirm: _fr ? 'Save decision' : 'حفظ القرار',
      required: !approve,
    );
    if (note == null || (!approve && note.trim().isEmpty) || !mounted ||
        _client.auth.currentUser?.id != sessionUserId ||
        sessionRevision != _sessionRevision) return;
    setState(() => _updatingId = id);
    try {
      final result = await _client
          .from('artisan_verification_requests')
          .update({
            'status': approve ? 'approved' : 'rejected',
            'reviewer_note': note.isEmpty ? null : note,
            'reviewed_by': sessionUserId,
            'reviewed_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .eq('status', 'pending')
          .select('id');
      if (result.isEmpty) throw StateError('Verification request was already reviewed.');
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(approve
              ? (_fr
                  ? 'Approval recorded. The artisan verification badge is not activated yet.'
                  : 'تم تسجيل قبول الطلب، لكن شارة التوثيق لم تُفعّل بعد.')
              : (_fr ? 'Verification request rejected.' : 'تم رفض طلب التوثيق.')),
        ));
        setState(_refresh);
      }
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == sessionUserId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to review this verification request.' : 'تعذّرت مراجعة طلب التوثيق. تحقق من الصلاحيات وحالة الطلب.'),
        ));
      }
    } finally {
      if (mounted &&
          _client.auth.currentUser?.id == sessionUserId &&
          sessionRevision == _sessionRevision) {
        setState(() => _updatingId = null);
      }
    }
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _shortId(dynamic value) {
    final text = value?.toString() ?? '';
    return text.length > 8 ? '${text.substring(0, 8)}…' : text;
  }

  Widget _asyncList({
    required Future<List<dynamic>> future,
    required String emptyText,
    required Widget Function(Map<String, dynamic>) itemBuilder,
  }) {
    return FutureBuilder<List<dynamic>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_fr ? 'Unable to load data.' : 'تعذّر تحميل البيانات.'),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => setState(_refresh),
                  child: Text(_fr ? 'Retry' : 'إعادة المحاولة'),
                ),
              ]),
            ),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final rows = snapshot.data!.cast<Map<String, dynamic>>();
        if (rows.isEmpty) return Center(child: Text(emptyText));
        return RefreshIndicator(
          onRefresh: () async => setState(_refresh),
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: rows.length,
            itemBuilder: (context, index) => itemBuilder(rows[index]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(fr ? 'Administrative requests' : 'إدارة الطلبات الإدارية'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: fr ? 'Refresh' : 'تحديث',
              onPressed: () => setState(_refresh),
              icon: const Icon(Icons.refresh_rounded),
            ),
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
          ],
          bottom: TabBar(
            controller: _tabs,
            isScrollable: true,
            indicatorColor: const Color(0xFFD9A441),
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: const Icon(Icons.receipt_long_outlined), text: fr ? 'Subscriptions' : 'الاشتراكات'),
              Tab(icon: const Icon(Icons.person_remove_outlined), text: fr ? 'Account deletion' : 'حذف الحساب'),
              Tab(icon: const Icon(Icons.verified_user_outlined), text: fr ? 'Verification' : 'توثيق الحرفيين'),
              Tab(icon: const Icon(Icons.price_change_outlined), text: fr ? 'Plans' : 'الخطط والأسعار'),
              Tab(icon: const Icon(Icons.account_balance_wallet_outlined), text: fr ? 'Payment' : 'طرق الدفع'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            _asyncList(
              future: _subscriptionsFuture,
              emptyText: fr ? 'No subscription requests.' : 'لا توجد طلبات اشتراك.',
              itemBuilder: (row) {
                final status = row['status']?.toString() ?? '';
                final plan = row['subscription_plans'] as Map<String, dynamic>?;
                final planName = plan?[_fr ? 'name_fr' : 'name_ar']?.toString() ?? '';
                final id = row['id'].toString();
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(planName.isEmpty ? (_fr ? 'Subscription' : 'اشتراك') : planName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                        Chip(label: Text(status == 'pending_review'
                            ? (_fr ? 'Pending' : 'قيد المراجعة')
                            : status == 'approved' ? (_fr ? 'Approved' : 'مقبول') : (_fr ? 'Rejected' : 'مرفوض'))),
                      ]),
                      Text(_fr ? 'Artisan: ${_shortId(row['artisan_id'])}' : 'الحرفي: ${_shortId(row['artisan_id'])}'),
                      const SizedBox(height: 5),
                      Text(_fr
                          ? '${row['duration_months']} month(s) · ${row['price_dzd']} DZD'
                          : 'المدة: ${row['duration_months']} شهر · المبلغ: ${row['price_dzd']} دج'),
                      Text(_fr
                          ? 'Payment: ${row['payment_method']} · Transaction: ${row['transaction_number']}'
                          : 'طريقة الدفع: ${row['payment_method']} · رقم العملية: ${row['transaction_number']}'),
                      if (_date(row['created_at']).isNotEmpty)
                        Text(_date(row['created_at']), style: const TextStyle(color: Colors.black54, fontSize: 12)),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: OutlinedButton.icon(
                          onPressed: _updatingId == id ? null : () => _openReceipt(row),
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: Text(_fr ? 'View payment receipt' : 'عرض وصل الدفع'),
                        ),
                      ),
                      if (status == 'pending_review') ...[
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(child: OutlinedButton(
                            onPressed: _updatingId == id ? null : () => _reviewSubscription(row, approve: false),
                            child: Text(_fr ? 'Reject' : 'رفض'),
                          )),
                          const SizedBox(width: 8),
                          Expanded(child: FilledButton(
                            onPressed: _updatingId == id ? null : () => _reviewSubscription(row, approve: true),
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                            child: Text(_fr ? 'Approve' : 'موافقة'),
                          )),
                        ]),
                        if (_updatingId == id) const LinearProgressIndicator(),
                      ],
                      if (status == 'rejected' && (row['rejection_reason'] ?? '').toString().isNotEmpty)
                        Text(_fr ? 'Reason: ${row['rejection_reason']}' : 'سبب الرفض: ${row['rejection_reason']}'),
                    ]),
                  ),
                );
              },
            ),
            _asyncList(
              future: _deletionsFuture,
              emptyText: fr ? 'No account deletion requests.' : 'لا توجد طلبات حذف حساب.',
              itemBuilder: (row) {
                final status = row['status']?.toString() ?? '';
                final id = row['id'].toString();
                final pending = status == 'requested';
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(fr ? 'Request #${_shortId(id)}' : 'طلب حذف #${_shortId(id)}',
                            style: const TextStyle(fontWeight: FontWeight.bold))),
                        Chip(label: Text(status)),
                      ]),
                      Text(fr ? 'Account: ${_shortId(row['user_id'])}' : 'الحساب: ${_shortId(row['user_id'])}'),
                      if ((row['reason'] ?? '').toString().trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(row['reason'].toString()),
                      ],
                      if (_date(row['created_at']).isNotEmpty)
                        Text(_date(row['created_at']), style: const TextStyle(color: Colors.black54, fontSize: 12)),
                      if ((row['admin_note'] ?? '').toString().trim().isNotEmpty)
                        Text(fr ? 'Admin note: ${row['admin_note']}' : 'ملاحظة المشرف: ${row['admin_note']}'),
                      if (pending) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline, size: 18, color: Color(0xFF8A641B)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  fr
                                      ? 'Approval records the decision only; it does not automatically delete the account.'
                                      : 'الموافقة تسجّل القرار فقط، ولا تحذف الحساب تلقائياً.',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF765719), height: 1.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(child: OutlinedButton(
                            onPressed: _updatingId == id ? null : () => _reviewDeletion(row, approve: false),
                            child: Text(fr ? 'Reject' : 'رفض'),
                          )),
                          const SizedBox(width: 8),
                          Expanded(child: FilledButton(
                            onPressed: _updatingId == id ? null : () => _reviewDeletion(row, approve: true),
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                            child: Text(fr ? 'Approve' : 'موافقة'),
                          )),
                        ]),
                        if (_updatingId == id) const LinearProgressIndicator(),
                      ],
                    ]),
                  ),
                );
              },
            ),
            _asyncList(
              future: _verificationFuture,
              emptyText: fr ? 'No verification requests.' : 'لا توجد طلبات توثيق.',
              itemBuilder: (row) {
                final status = row['status']?.toString() ?? '';
                final id = row['id'].toString();
                final pending = status == 'pending';
                final documents = row['documents'];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(fr ? 'Verification #${_shortId(id)}' : 'طلب توثيق #${_shortId(id)}',
                            style: const TextStyle(fontWeight: FontWeight.bold))),
                        Chip(label: Text(status == 'pending' ? (fr ? 'Pending' : 'قيد المراجعة') : status)),
                      ]),
                      Text(fr ? 'Artisan: ${_shortId(row['artisan_id'])}' : 'الحرفي: ${_shortId(row['artisan_id'])}'),
                      if (documents != null && documents.toString() != '[]') ...[
                        const SizedBox(height: 8),
                        Text(fr ? 'Submitted documents:' : 'الوثائق المرفقة:' , style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(documents.toString(), style: const TextStyle(fontSize: 12, color: Colors.black54)),
                      ],
                      if (_date(row['created_at']).isNotEmpty)
                        Text(_date(row['created_at']), style: const TextStyle(color: Colors.black54, fontSize: 12)),
                      if (pending)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            fr
                                ? 'Important: recording approval does not activate the public verification badge. That requires an additional administrator permission.'
                                : 'تنبيه: تسجيل قبول الطلب لا يفعّل شارة التوثيق الظاهرة للعموم؛ يتطلب ذلك صلاحية إدارية إضافية.',
                            style: const TextStyle(
                              color: Color(0xFF765719),
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ),
                      if ((row['reviewer_note'] ?? '').toString().trim().isNotEmpty)
                        Text(fr ? 'Reviewer note: ${row['reviewer_note']}' : 'ملاحظة المراجع: ${row['reviewer_note']}'),
                      if (pending) ...[
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(child: OutlinedButton(
                            onPressed: _updatingId == id ? null : () => _reviewVerification(row, approve: false),
                            child: Text(fr ? 'Reject' : 'رفض'),
                          )),
                          const SizedBox(width: 8),
                          Expanded(child: FilledButton(
                            onPressed: _updatingId == id ? null : () => _reviewVerification(row, approve: true),
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                            child: Text(fr ? 'Approve' : 'موافقة'),
                          )),
                        ]),
                        if (_updatingId == id) const LinearProgressIndicator(),
                      ],
                    ]),
                  ),
                );
              },
            ),
            _asyncList(
              future: _plansFuture,
              emptyText: fr ? 'No subscription plans configured.' : 'لا توجد خطط اشتراك.',
              itemBuilder: (row) {
                final id = row['id'].toString();
                final active = row['is_active'] == true;
                final price = row['price_dzd'];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                fr ? row['name_fr'].toString() : row['name_ar'].toString(),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            Chip(
                              label: Text(active ? (fr ? 'Active' : 'مفعّلة') : (fr ? 'Disabled' : 'غير مفعّلة')),
                            ),
                          ],
                        ),
                        Text(fr
                            ? '${row['duration_months']} month(s) · ${price ?? 'Price not set'} DZD'
                            : 'المدة: ${row['duration_months']} شهر · السعر: ${price == null ? 'غير محدد' : '$price دج'}'),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _updatingId == id ? null : () => _configurePlan(row),
                            icon: const Icon(Icons.tune_rounded),
                            label: Text(fr ? 'Configure price and availability' : 'ضبط السعر وحالة التفعيل'),
                          ),
                        ),
                        if (_updatingId == id) const LinearProgressIndicator(),
                      ],
                    ),
                  ),
                );
              },
            ),
            _asyncList(
              future: _paymentMethodsFuture,
              emptyText: fr ? 'No payment methods.' : 'لا توجد طرق دفع.',
              itemBuilder: (row) {
                final id = row['id'].toString();
                final enabled = row['is_enabled'] == true;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                fr ? row['name_fr'].toString() : row['name_ar'].toString(),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            Chip(label: Text(enabled ? (fr ? 'Enabled' : 'مفعّلة') : (fr ? 'Disabled' : 'غير مفعّلة'))),
                          ],
                        ),
                        Text(fr
                            ? 'Account: ${(row['account_identifier'] ?? '').toString().isEmpty ? 'Not configured' : row['account_identifier']}'
                            : 'الحساب: ${(row['account_identifier'] ?? '').toString().isEmpty ? 'غير مضبوط' : row['account_identifier']}'),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _updatingId == id ? null : () => _configurePaymentMethod(row),
                            icon: const Icon(Icons.settings_outlined),
                            label: Text(fr ? 'Configure payment details' : 'إعداد بيانات الدفع'),
                          ),
                        ),
                        if (_updatingId == id) const LinearProgressIndicator(),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
