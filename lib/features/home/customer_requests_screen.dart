import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import 'conversation_screen.dart';
import 'service_quotes_panel.dart';
import 'service_bookings_panel.dart';

class CustomerRequestsScreen extends StatefulWidget {
  const CustomerRequestsScreen({super.key, required this.onLocaleChanged});

  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<CustomerRequestsScreen> createState() => _CustomerRequestsScreenState();
}

class _CustomerRequestsScreenState extends State<CustomerRequestsScreen> {
  final _client = Supabase.instance.client;
  late Future<List<dynamic>> _requestsFuture;
  StreamSubscription<AuthState>? _authSubscription;
  String? _sessionUserId;
  int _loadRevision = 0;
  bool get _fr => AppText.isFrench(context);

  String _shortId(dynamic value) {
    final id = value?.toString() ?? '';
    return id.length <= 8 ? id : id.substring(0, 8);
  }

  @override
  void initState() {
    super.initState();
    _sessionUserId = _client.auth.currentUser?.id;
    _requestsFuture = _load();
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      final nextUserId = state.session?.user.id;
      if (nextUserId == _sessionUserId) return;
      _sessionUserId = nextUserId;
      if (!mounted) return;
      setState(() => _requestsFuture = _loadForUser(nextUserId));
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<List<dynamic>> _load() =>
      _loadForUser(_client.auth.currentUser?.id);

  bool _sessionContextIsCurrent(String userId, int revision) =>
      mounted &&
      _client.auth.currentUser?.id == userId &&
      _sessionUserId == userId &&
      _loadRevision == revision;

  Future<List<dynamic>> _loadForUser(String? userId) async {
    final revision = ++_loadRevision;
    if (userId == null) return [];
    final rows = await _client
        .from('service_requests')
        .select('id,artisan_id,description,status,proposed_at,created_at,reviews(id,rating,body)')
        .eq('customer_id', userId)
        .order('created_at', ascending: false);
    if (!_sessionContextIsCurrent(userId, revision)) return [];
    return rows;
  }

  String _status(String value) {
    if (_fr) {
      switch (value) {
        case 'pending': return 'En attente';
        case 'accepted': return 'Acceptée';
        case 'rejected': return 'Refusée';
        case 'completed': return 'Terminée';
        case 'cancelled': return 'Annulée';
        default: return value;
      }
    }
    switch (value) {
      case 'pending': return 'قيد الانتظار';
      case 'accepted': return 'مقبولة';
      case 'rejected': return 'مرفوضة';
      case 'completed': return 'مكتملة';
      case 'cancelled': return 'ملغاة';
      default: return value;
    }
  }

  Color _statusColor(String value) {
    switch (value) {
      case 'accepted':
      case 'completed':
        return const Color(0xFF193A63);
      case 'rejected':
      case 'cancelled':
        return Colors.red.shade700;
      default:
        return Colors.orange.shade800;
    }
  }

  String _dateTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} · $hour:$minute';
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _cancelRequest(Map<String, dynamic> request) async {
    final user = _client.auth.currentUser;
    if (user == null || user.id != _sessionUserId) return;
    final revision = _loadRevision;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_fr ? 'Cancel request?' : 'إلغاء الطلب؟'),
        content: Text(_fr
            ? 'You can cancel only while the artisan has not accepted the request.'
            : 'يمكنك إلغاء الطلب ما دام الحرفي لم يقبله بعد.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_fr ? 'Keep request' : 'الاحتفاظ بالطلب'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_fr ? 'Cancel request' : 'إلغاء الطلب'),
          ),
        ],
      ),
    );
    if (confirmed != true || !_sessionContextIsCurrent(user.id, revision)) return;
    try {
      final updated = await _client
          .from('service_requests')
          .update({'status': 'cancelled'})
          .eq('id', request['id'])
          .eq('customer_id', user.id)
          .eq('status', 'pending')
          .select('id');
      if (!_sessionContextIsCurrent(user.id, revision)) return;
      if (updated.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'The request could not be cancelled. It may already have changed.'
              : 'تعذّر إلغاء الطلب، ربما تغيّرت حالته بالفعل.'),
        ));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Request cancelled.' : 'تم إلغاء الطلب.'),
        ));
      }
      setState(() => _requestsFuture = _load());
    } catch (_) {
      if (!_sessionContextIsCurrent(user.id, revision)) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_fr
            ? 'Cancellation is not available for this request.'
            : 'لا يمكن إلغاء هذا الطلب حالياً.'),
      ));
    }
  }

  Future<void> _writeReview(Map<String, dynamic> request) async {
    final user = _client.auth.currentUser;
    if (user == null || user.id != _sessionUserId) return;
    final revision = _loadRevision;
    var rating = 5;
    final body = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(_fr ? 'Rate this service' : 'قيّم هذه الخدمة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_fr ? 'How was your experience?' : 'كيف كانت تجربتك مع الحرفي؟'),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                children: List.generate(5, (index) => IconButton(
                  tooltip: '${index + 1}/5',
                  onPressed: () => refresh(() => rating = index + 1),
                  icon: Icon(
                    index < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: const Color(0xFFE0A52B),
                    size: 32,
                  ),
                )),
              ),
              TextField(
                controller: body,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: _fr ? 'Comment (optional)' : 'تعليق (اختياري)',
                  hintText: _fr ? 'Share a useful detail about the service' : 'شارك رأيك حول جودة الخدمة',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_fr ? 'Cancel' : 'إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(_fr ? 'Submit review' : 'إرسال التقييم')),
          ],
        ),
      ),
    );
    if (submitted == true) {
      try {
        if (!_sessionContextIsCurrent(user.id, revision)) {
          body.dispose();
          return;
        }
        await _client.from('reviews').insert({
          'request_id': request['id'],
          'customer_id': user.id,
          'artisan_id': request['artisan_id'],
          'rating': rating,
          'body': body.text.trim().isEmpty ? null : body.text.trim(),
        });
        if (_sessionContextIsCurrent(user.id, revision)) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_fr ? 'Thank you for your review.' : 'شكراً لك، تم إرسال تقييمك.'),
          ));
          setState(() => _requestsFuture = _load());
        }
      } catch (_) {
        if (_sessionContextIsCurrent(user.id, revision)) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_fr ? 'Could not submit the review. It may already exist.' : 'تعذّر إرسال التقييم، ربما سبق تقييم هذا الطلب.'),
          ));
        }
      }
    }
    body.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(fr ? 'My requests' : 'طلباتي'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: FutureBuilder<List<dynamic>>(
          key: ValueKey(_sessionUserId),
          future: _requestsFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(fr ? 'Unable to load your requests.' : 'تعذّر تحميل طلباتك.'),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => setState(() => _requestsFuture = _load()),
                      child: Text(fr ? 'Retry' : 'إعادة المحاولة'),
                    ),
                  ]),
                ),
              );
            }
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final requests = snapshot.data!;
            if (requests.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.inbox_outlined, size: 58, color: Color(0xFF193A63)),
                    const SizedBox(height: 12),
                    Text(fr ? 'You have not sent any requests yet.' : 'ما بعثتش حتى طلب خدمة لحد الآن.', textAlign: TextAlign.center),
                  ]),
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () async => setState(() => _requestsFuture = _load()),
              child: ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: requests.length,
                itemBuilder: (context, index) {
                  final row = requests[index] as Map<String, dynamic>;
                  final status = row['status']?.toString() ?? 'pending';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(fr ? 'Request #${_shortId(row['id'])}' : 'طلب رقم ${_shortId(row['id'])}', style: const TextStyle(fontWeight: FontWeight.bold))),
                          Chip(
                            label: Text(_status(status), style: TextStyle(color: _statusColor(status), fontWeight: FontWeight.w600)),
                            backgroundColor: _statusColor(status).withValues(alpha: 0.10),
                            side: BorderSide.none,
                          ),
                        ]),
                        if (_date(row['created_at']).isNotEmpty) Text(_date(row['created_at']), style: const TextStyle(color: Colors.black54, fontSize: 12)),
                        const SizedBox(height: 10),
                        Text(row['description']?.toString() ?? '', style: const TextStyle(height: 1.5)),
                        if (row['proposed_at'] != null) ...[
                          const SizedBox(height: 8),
                          Text(fr ? 'Suggested appointment: ${_dateTime(row['proposed_at'])}' : 'الموعد المقترح: ${_dateTime(row['proposed_at'])}', style: const TextStyle(color: Colors.black54)),
                        ],
                        ServiceQuotesPanel(
                          requestId: row['id'].toString(),
                          isArtisan: false,
                          requestPending: status == 'pending',
                        ),
                        ServiceBookingsPanel(
                          requestId: row['id'].toString(),
                          isArtisan: false,
                          requestStatus: status,
                          artisanId: row['artisan_id']?.toString(),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => ConversationScreen(
                                  requestId: row['id'].toString(),
                                  title: fr ? 'Chat with artisan' : 'محادثة مع الحرفي',
                                  onLocaleChanged: widget.onLocaleChanged,
                                ),
                              )),
                              icon: const Icon(Icons.chat_bubble_outline_rounded),
                              label: Text(fr ? 'Open conversation' : 'فتح المحادثة'),
                            ),
                            if (status == 'pending')
                              OutlinedButton.icon(
                                onPressed: () => _cancelRequest(row),
                                icon: const Icon(Icons.cancel_outlined),
                                label: Text(fr ? 'Cancel request' : 'إلغاء الطلب'),
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
                              ),
                          ],
                        ),
                        if (status == 'completed') ...[
                          const SizedBox(height: 12),
                          Builder(builder: (context) {
                            final reviewValue = row['reviews'];
                            final review = reviewValue is Map<String, dynamic>
                                ? reviewValue
                                : (reviewValue is List && reviewValue.isNotEmpty ? reviewValue.first as Map<String, dynamic> : null);
                            if (review != null) {
                              final stars = (review['rating'] as num?)?.toInt() ?? 0;
                              return Row(children: [
                                const Icon(Icons.star_rounded, color: Color(0xFFE0A52B)),
                                const SizedBox(width: 5),
                                Text(fr ? 'Your review: $stars/5' : 'تقييمك: $stars/5', style: const TextStyle(fontWeight: FontWeight.w600)),
                              ]);
                            }
                            return Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: OutlinedButton.icon(
                                onPressed: () => _writeReview(row),
                                icon: const Icon(Icons.star_outline_rounded),
                                label: Text(fr ? 'Rate this service' : 'قيّم الخدمة'),
                              ),
                            );
                          }),
                        ],
                      ]),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
