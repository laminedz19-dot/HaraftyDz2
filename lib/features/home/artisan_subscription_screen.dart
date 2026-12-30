import 'dart:async';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import '../../core/widgets/sticky_bottom_action.dart';

class ArtisanSubscriptionScreen extends StatefulWidget {
  const ArtisanSubscriptionScreen({super.key});

  @override
  State<ArtisanSubscriptionScreen> createState() => _ArtisanSubscriptionScreenState();
}

class _ArtisanSubscriptionScreenState extends State<ArtisanSubscriptionScreen> {
  final _client = Supabase.instance.client;
  final _transaction = TextEditingController();
  final _picker = ImagePicker();

  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _paymentMethods = [];
  String? _selectedPlanId;
  String? _paymentMethod;
  XFile? _receipt;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  String? _notice;
  StreamSubscription<AuthState>? _authSubscription;
  int _sessionRevision = 0;
  String? _sessionUserId;

  bool _isCurrentSession(int revision, String userId) =>
      mounted &&
      revision == _sessionRevision &&
      _client.auth.currentUser?.id == userId;

  bool get _fr => AppText.isFrench(context);
  bool get _hasPending => _requests.any((row) => row['status'] == 'pending_review');

  Map<String, dynamic>? get _selectedPaymentMethod {
    for (final method in _paymentMethods) {
      if (method['code']?.toString() == _paymentMethod) return method;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _sessionUserId = _client.auth.currentUser?.id;
    _authSubscription = _client.auth.onAuthStateChange.listen((data) {
      final nextUserId = data.session?.user.id;
      if (nextUserId == _sessionUserId) return;
      _sessionRevision++;
      _sessionUserId = nextUserId;
      _transaction.clear();
      if (!mounted) return;
      setState(() {
        _requests = [];
        _plans = [];
        _paymentMethods = [];
        _selectedPlanId = null;
        _paymentMethod = null;
        _receipt = null;
        _error = null;
        _notice = null;
        _submitting = false;
        _loading = nextUserId != null;
      });
      if (nextUserId != null) {
        _load();
      }
    });
    if (_sessionUserId == null) {
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _transaction.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final userId = _client.auth.currentUser?.id;
    final revision = _sessionRevision;
    if (userId == null || userId != _sessionUserId) {
      if (mounted && revision == _sessionRevision) {
        setState(() {
          _loading = false;
          _requests = [];
          _error = null;
        });
      }
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        _client.from('subscription_plans')
            .select('id,code,name_ar,name_fr,duration_months,price_dzd')
            .eq('is_active', true)
            .order('duration_months'),
        _client.from('artisan_subscriptions')
            .select('id,status,duration_months,price_dzd,payment_method,transaction_number,rejection_reason,created_at')
            .eq('artisan_id', userId)
            .order('created_at', ascending: false)
            .limit(10),
        _client.from('payment_methods')
            .select('code,name_ar,name_fr,account_holder,account_identifier,instructions_ar,instructions_fr')
            .eq('is_enabled', true)
            .order('code'),
      ]);
      if (!_isCurrentSession(revision, userId)) return;
      final plans = (results[0] as List)
          .cast<Map<String, dynamic>>()
          .where((row) => row['price_dzd'] != null)
          .toList();
      setState(() {
        _plans = plans;
        _requests = (results[1] as List).cast<Map<String, dynamic>>();
        _paymentMethods = (results[2] as List).cast<Map<String, dynamic>>();
        if (_paymentMethod == null || !_paymentMethods.any((method) => method['code'] == _paymentMethod)) {
          _paymentMethod = _paymentMethods.isEmpty ? null : _paymentMethods.first['code'].toString();
        }
        if (_selectedPlanId == null ||
            !plans.any((plan) => plan['id'].toString() == _selectedPlanId)) {
          _selectedPlanId = plans.isEmpty ? null : plans.first['id'].toString();
        }
        _loading = false;
      });
    } catch (_) {
      if (!_isCurrentSession(revision, userId)) return;
      setState(() {
        _loading = false;
        _error = _fr
            ? 'Unable to load subscription information. Please retry.'
            : 'تعذّر تحميل معلومات الاشتراك. حاول مجدداً.';
      });
    }
  }

  Future<void> _pickReceipt() async {
    final userId = _client.auth.currentUser?.id;
    final revision = _sessionRevision;
    if (userId == null || userId != _sessionUserId) return;
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
      );
      if (!_isCurrentSession(revision, userId)) return;
      if (file != null) {
        setState(() {
          _receipt = file;
          _error = null;
        });
      }
    } catch (_) {
      if (!_isCurrentSession(revision, userId)) return;
      setState(() {
        _error = _fr
            ? 'Unable to open the image gallery.'
            : 'تعذّر فتح معرض الصور.';
      });
    }
  }

  String _mimeType(String extension) {
    switch (extension) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _submit() async {
    final userId = _client.auth.currentUser?.id;
    final revision = _sessionRevision;
    if (userId == null || userId != _sessionUserId || _submitting) return;
    if (_hasPending) {
      setState(() => _error = _fr
          ? 'You already have a request waiting for review.'
          : 'لديك طلب اشتراك قيد المراجعة بالفعل.');
      return;
    }
    final selected = _plans.where(
      (plan) => plan['id'].toString() == _selectedPlanId,
    );
    if (selected.isEmpty) {
      setState(() => _error = _fr
          ? 'Choose an available subscription plan.'
          : 'اختر خطة اشتراك متاحة.');
      return;
    }
    final plan = Map<String, dynamic>.from(selected.first);
    final paymentMethod = _paymentMethod;
    final receipt = _receipt;
    final transactionNumber = _transaction.text.trim();
    if (paymentMethod == null) {
      setState(() => _error = _fr
          ? 'No payment method is currently available.'
          : 'لا توجد طريقة دفع مفعّلة حالياً.');
      return;
    }
    if (transactionNumber.isEmpty) {
      setState(() => _error = _fr
          ? 'Enter the payment transaction number.'
          : 'أدخل رقم عملية الدفع.');
      return;
    }
    if (receipt == null) {
      setState(() => _error = _fr
          ? 'Attach a photo of the payment receipt.'
          : 'أرفق صورة وصل الدفع.');
      return;
    }

    setState(() { _submitting = true; _error = null; _notice = null; });
    try {
      final file = File(receipt.path);
      final size = await file.length();
      if (!_isCurrentSession(revision, userId)) return;
      if (size > 5 * 1024 * 1024) {
        throw StateError(_fr
            ? 'The receipt image must be 5 MB or less.'
            : 'يجب ألا يتجاوز حجم صورة الوصل 5 ميغابايت.');
      }
      final extension = receipt.name.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        throw StateError(_fr
            ? 'Use a JPG, PNG or WEBP image.'
            : 'استعمل صورة بصيغة JPG أو PNG أو WEBP.');
      }

      final uploadedPath = '$userId/${DateTime.now().microsecondsSinceEpoch}.$extension';
      await _client.storage.from('subscription-receipts').upload(
        uploadedPath,
        file,
        fileOptions: FileOptions(
          contentType: _mimeType(extension),
          upsert: false,
        ),
      );
      if (!_isCurrentSession(revision, userId)) return;

      await _client.from('artisan_subscriptions').insert({
        'artisan_id': userId,
        'plan_id': plan['id'],
        'duration_months': plan['duration_months'],
        'price_dzd': plan['price_dzd'],
        'transaction_number': transactionNumber,
        'payment_method': paymentMethod,
        'receipt_path': uploadedPath,
      });
      if (!_isCurrentSession(revision, userId)) return;

      _transaction.clear();
      setState(() {
        _receipt = null;
        _notice = _fr
            ? 'Your request was sent. It will be activated after administrator review.'
            : 'تم إرسال طلبك. يُفعّل الاشتراك بعد مراجعة المشرف والموافقة عليه.';
      });
      await _load();
    } catch (error) {
      if (!_isCurrentSession(revision, userId)) return;
      final message = error is StateError
          ? error.message.toString()
          : (_fr
              ? 'Could not submit the subscription request. Check the information and try again.'
              : 'تعذّر إرسال طلب الاشتراك. تحقق من المعلومات ثم حاول مجدداً.');
      setState(() => _error = message);
    } finally {
      if (_isCurrentSession(revision, userId)) {
        setState(() => _submitting = false);
      }
    }
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _status(String value) {
    switch (value) {
      case 'pending_review':
        return _fr ? 'Pending review' : 'قيد المراجعة';
      case 'approved':
        return _fr ? 'Approved' : 'مقبول';
      case 'rejected':
        return _fr ? 'Rejected' : 'مرفوض';
      default:
        return value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    final payment = _selectedPaymentMethod;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(fr ? 'Subscription and activation' : 'الاشتراك والتفعيل'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
        ),
        bottomNavigationBar: _loading
            ? null
            : StickyBottomAction(
                label: fr ? 'Submit activation request' : 'إرسال طلب التفعيل',
                icon: Icons.lock_open_rounded,
                loading: _submitting,
                enabled: !_hasPending && _plans.isNotEmpty && _paymentMethods.isNotEmpty,
                onPressed: _submit,
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_error != null) _SubscriptionMessage(message: _error!, error: true),
                    if (_notice != null) _SubscriptionMessage(message: _notice!, error: false),
                    if (_hasPending)
                      _SubscriptionMessage(
                        message: fr
                            ? 'Your latest request is waiting for administrator review. You cannot submit another request until it is reviewed.'
                            : 'طلبك الأخير ينتظر مراجعة المشرف. لا يمكنك إرسال طلب جديد قبل مراجعة الطلب الحالي.',
                        error: false,
                      ),
                    Text(
                      fr ? 'Available plans' : 'خطط الاشتراك المتاحة',
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    if (_plans.isEmpty)
                      _SubscriptionMessage(
                        message: fr
                            ? 'No active plans are available at the moment. Please check again later.'
                            : 'لا توجد خطط مفعّلة حالياً. يرجى العودة لاحقاً.',
                        error: false,
                      )
                    else
                      ..._plans.map((plan) {
                        final id = plan['id'].toString();
                        final selected = id == _selectedPlanId;
                        final name = fr ? plan['name_fr'] : plan['name_ar'];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 9),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: selected
                                  ? const Color(0xFF193A63)
                                  : const Color(0xFFDCE3ED),
                              width: selected ? 1.6 : 1,
                            ),
                          ),
                          child: RadioListTile<String>(
                            value: id,
                            groupValue: _selectedPlanId,
                            onChanged: _hasPending
                                ? null
                                : (value) => setState(() => _selectedPlanId = value),
                            activeColor: const Color(0xFF193A63),
                            title: Text(name.toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(fr
                                ? '${plan['duration_months']} month(s) · ${plan['price_dzd']} DZD'
                                : '${plan['duration_months']} شهر · ${plan['price_dzd']} دج'),
                          ),
                        );
                      }),
                    const SizedBox(height: 16),
                    Text(fr ? 'Payment details' : 'معلومات الدفع', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    if (_paymentMethods.isEmpty)
                      _SubscriptionMessage(
                        message: fr
                            ? 'No payment method is enabled yet. Please contact the administrator.'
                            : 'لم يتم تفعيل أي طريقة دفع بعد. يرجى التواصل مع المشرف.',
                        error: false,
                      )
                    else ...[
                      DropdownButtonFormField<String>(
                        value: _paymentMethod,
                        decoration: InputDecoration(
                          labelText: fr ? 'Payment method' : 'طريقة الدفع',
                          border: const OutlineInputBorder(),
                        ),
                        items: _paymentMethods.map((method) => DropdownMenuItem<String>(
                          value: method['code'].toString(),
                          child: Text(fr ? method['name_fr'].toString() : method['name_ar'].toString()),
                        )).toList(),
                        onChanged: _hasPending ? null : (value) {
                          setState(() => _paymentMethod = value);
                        },
                      ),
                      if (payment != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: const Color(0xFFDCE3ED)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(fr ? 'Transfer to this account' : 'حوّل المبلغ إلى الحساب التالي',
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Text(fr ? 'Account holder: ${payment['account_holder']}' : 'صاحب الحساب: ${payment['account_holder']}'),
                              SelectableText(
                                payment['account_identifier']?.toString() ?? '',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF193A63)),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                (fr ? payment['instructions_fr'] : payment['instructions_ar'])?.toString() ?? '',
                                style: const TextStyle(height: 1.5, color: Colors.black54),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _transaction,
                      enabled: !_hasPending,
                      maxLength: 120,
                      decoration: InputDecoration(
                        labelText: fr ? 'Transaction number *' : 'رقم عملية الدفع *',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _hasPending ? null : _pickReceipt,
                      icon: const Icon(Icons.attach_file_rounded),
                      label: Text(_receipt?.name ??
                          (fr ? 'Attach payment receipt image *' : 'إرفاق صورة وصل الدفع *')),
                    ),
                    const SizedBox(height: 24),
                    Text(fr ? 'Recent requests' : 'طلبات الاشتراك السابقة', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (_requests.isEmpty)
                      Text(fr ? 'No requests yet.' : 'ما عندك حتى طلب اشتراك سابق.', style: const TextStyle(color: Colors.black54))
                    else
                      ..._requests.map((row) => Card(
                        child: ListTile(
                          title: Text(fr
                              ? '${row['duration_months']} month(s) · ${row['price_dzd']} DZD'
                              : '${row['duration_months']} شهر · ${row['price_dzd']} دج'),
                          subtitle: Text([
                            _status(row['status']?.toString() ?? ''),
                            if (_date(row['created_at']).isNotEmpty) _date(row['created_at']),
                            if ((row['rejection_reason'] ?? '').toString().trim().isNotEmpty)
                              row['rejection_reason'].toString(),
                          ].join(' · ')),
                          leading: const Icon(Icons.receipt_long_outlined, color: Color(0xFF193A63)),
                        ),
                      )),
                  ],
                ),
              ),
      ),
    );
  }
}

class _SubscriptionMessage extends StatelessWidget {
  const _SubscriptionMessage({required this.message, required this.error});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: error ? const Color(0xFFFFE8E5) : const Color(0xFFEAF1F8),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Text(
          message,
          style: TextStyle(
            color: error ? const Color(0xFF9D2820) : const Color(0xFF193A63),
            height: 1.5,
          ),
        ),
      );
}
