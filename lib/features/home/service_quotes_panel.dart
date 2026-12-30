import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

class ServiceQuotesPanel extends StatefulWidget {
  const ServiceQuotesPanel({
    super.key,
    required this.requestId,
    required this.isArtisan,
    required this.requestPending,
  });

  final String requestId;
  final bool isArtisan;
  final bool requestPending;

  @override
  State<ServiceQuotesPanel> createState() => _ServiceQuotesPanelState();
}

class _ServiceQuotesPanelState extends State<ServiceQuotesPanel> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _quotes = [];
  bool _loading = true;
  bool _busy = false;
  String? _busyRequestId;
  int _loadRevision = 0;
  int _sessionRevision = 0;
  String? _activeUserId;
  late final StreamSubscription<AuthState> _authSubscription;
  bool get _fr => AppText.isFrench(context);

  @override
  void initState() {
    super.initState();
    _activeUserId = _client.auth.currentUser?.id;
    _authSubscription = _client.auth.onAuthStateChange.listen((data) {
      final nextUserId = data.session?.user.id;
      if (nextUserId == _activeUserId) return;
      _activeUserId = nextUserId;
      _sessionRevision++;
      _loadRevision++;
      if (!mounted) return;
      setState(() {
        _quotes = [];
        _loading = true;
        _busy = false;
        _busyRequestId = null;
      });
      _load();
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant ServiceQuotesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.requestId != widget.requestId) {
      _busy = false;
      _busyRequestId = null;
    }
    if (oldWidget.requestId != widget.requestId ||
        oldWidget.isArtisan != widget.isArtisan ||
        oldWidget.requestPending != widget.requestPending) {
      _load();
    }
  }

  Future<void> _load() async {
    final user = _client.auth.currentUser;
    final sessionRevision = _sessionRevision;
    final requestId = widget.requestId;
    final revision = ++_loadRevision;
    if (user == null) {
      if (mounted) {
        setState(() {
          _quotes = [];
          _loading = false;
        });
      }
      return;
    }
    setState(() => _loading = true);
    try {
      final rows = await _client
          .from('service_quotes')
          .select('id,request_id,artisan_id,amount,currency,note,status,expires_at,accepted_at,created_at')
          .eq('request_id', requestId)
          .order('created_at', ascending: false);
      if (!mounted ||
          _client.auth.currentUser?.id != user.id ||
          sessionRevision != _sessionRevision ||
          widget.requestId != requestId ||
          revision != _loadRevision) return;
      setState(() {
        _quotes = rows.cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (_) {
      if (!mounted ||
          _client.auth.currentUser?.id != user.id ||
          sessionRevision != _sessionRevision ||
          widget.requestId != requestId ||
          revision != _loadRevision) return;
      setState(() => _loading = false);
    }
  }

  bool _quoteContextIsCurrent(String userId, String requestId) =>
      mounted &&
      _client.auth.currentUser?.id == userId &&
      widget.requestId == requestId &&
      widget.isArtisan &&
      widget.requestPending;

  Future<void> _createQuote() async {
    final user = _client.auth.currentUser;
    final sessionRevision = _sessionRevision;
    final requestId = widget.requestId;
    if (user == null || user.id != _client.auth.currentUser?.id || !widget.isArtisan || !widget.requestPending) return;
    final amount = TextEditingController();
    final note = TextEditingController();
    var expiryDays = 7;
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(_fr ? 'Send a price quote' : 'إرسال عرض سعر'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: _fr ? 'Amount (DZD) *' : 'السعر بالدينار الجزائري *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: note,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 1000,
                  decoration: InputDecoration(labelText: _fr ? 'Details (optional)' : 'تفاصيل العرض (اختياري)'),
                ),
                DropdownButtonFormField<int>(
                  value: expiryDays,
                  decoration: InputDecoration(labelText: _fr ? 'Valid for' : 'صالح لمدة'),
                  items: [1, 3, 7, 14, 30].map((days) => DropdownMenuItem(
                    value: days,
                    child: Text(_fr ? '$days day(s)' : '$days يوم'),
                  )).toList(),
                  onChanged: (value) { if (value != null) refresh(() => expiryDays = value); },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_fr ? 'Cancel' : 'إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(_fr ? 'Send quote' : 'إرسال العرض')),
          ],
        ),
      ),
    );
    final parsed = num.tryParse(amount.text.trim().replaceAll(',', '.'));
    if (submitted != true ||
        sessionRevision != _sessionRevision ||
        !_quoteContextIsCurrent(user.id, requestId)) {
      amount.dispose();
      note.dispose();
      return;
    }
    if (parsed == null || !parsed.isFinite || parsed <= 0 || parsed > 1000000000) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_fr ? 'Enter a valid positive amount.' : 'أدخل مبلغاً صحيحاً أكبر من الصفر.'),
      ));
      amount.dispose();
      note.dispose();
      return;
    }
    setState(() {
      _busy = true;
      _busyRequestId = requestId;
    });
    try {
      await _client.from('service_quotes').insert({
        'request_id': requestId,
        'artisan_id': user.id,
        'amount': parsed,
        'currency': 'DZD',
        'note': note.text.trim().isEmpty ? null : note.text.trim(),
        'expires_at': DateTime.now().toUtc().add(Duration(days: expiryDays)).toIso8601String(),
      });
      if (_quoteContextIsCurrent(user.id, requestId)) await _load();
    } catch (_) {
      if (_quoteContextIsCurrent(user.id, requestId)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to send the quote. Refresh and try again.' : 'تعذّر إرسال العرض. حدّث الصفحة وحاول مجدداً.'),
        ));
      }
    } finally {
      amount.dispose();
      note.dispose();
      if (mounted &&
          sessionRevision == _sessionRevision &&
          _client.auth.currentUser?.id == user.id &&
          _busyRequestId == requestId) {
        setState(() {
          _busy = false;
          _busyRequestId = null;
        });
      }
    }
  }

  Future<void> _changeStatus(Map<String, dynamic> quote, String status) async {
    final user = _client.auth.currentUser;
    final sessionRevision = _sessionRevision;
    final requestId = widget.requestId;
    if (user == null ||
        user.id != _client.auth.currentUser?.id ||
        quote['request_id']?.toString() != requestId ||
        quote['status'] != 'pending') return;
    setState(() {
      _busy = true;
      _busyRequestId = requestId;
    });
    try {
      final updated = await _client.from('service_quotes')
          .update({'status': status})
          .eq('id', quote['id'])
          .eq('request_id', requestId)
          .eq('status', 'pending')
          .select('id');
      if (updated.isEmpty) throw StateError('Quote status has changed.');
      if (mounted &&
          _client.auth.currentUser?.id == user.id &&
          sessionRevision == _sessionRevision &&
          widget.requestId == requestId) await _load();
    } catch (_) {
      if (mounted &&
          _client.auth.currentUser?.id == user.id &&
          sessionRevision == _sessionRevision &&
          widget.requestId == requestId) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'This quote could not be updated. It may have expired or changed.' : 'تعذّر تحديث العرض، ربما انتهت صلاحيته أو تغيرت حالته.'),
        ));
        await _load();
      }
    } finally {
      if (mounted &&
          sessionRevision == _sessionRevision &&
          _client.auth.currentUser?.id == user.id &&
          widget.requestId == requestId &&
          _busyRequestId == requestId) {
        setState(() {
          _busy = false;
          _busyRequestId = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  String _status(String status) {
    if (_fr) {
      switch (status) {
        case 'pending': return 'En attente';
        case 'accepted': return 'Accepté';
        case 'rejected': return 'Refusé';
        case 'withdrawn': return 'Retiré';
      }
    }
    switch (status) {
      case 'pending': return 'بانتظار الرد';
      case 'accepted': return 'مقبول';
      case 'rejected': return 'مرفوض';
      case 'withdrawn': return 'مسحوب';
      default: return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.request_quote_outlined, color: Color(0xFF193A63)),
              const SizedBox(width: 8),
              Expanded(child: Text(_fr ? 'Price quotes' : 'عروض الأسعار', style: const TextStyle(fontWeight: FontWeight.bold))),
              if (widget.isArtisan && widget.requestPending)
                TextButton.icon(
                  onPressed: _busy || _loading ? null : _createQuote,
                  icon: const Icon(Icons.add),
                  label: Text(_fr ? 'New quote' : 'عرض جديد'),
                ),
            ]),
            if (_loading)
              const Padding(padding: EdgeInsets.all(10), child: LinearProgressIndicator())
            else if (_quotes.isEmpty)
              Text(_fr ? 'No quotes yet.' : 'لا توجد عروض أسعار بعد.', style: const TextStyle(color: Colors.black54))
            else
              ..._quotes.map((quote) {
                final status = quote['status']?.toString() ?? 'pending';
                final expires = DateTime.tryParse(quote['expires_at']?.toString() ?? '')?.toLocal();
                final expired = expires != null && expires.isBefore(DateTime.now()) && status == 'pending';
                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F6FA),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(child: Text(
                          '${quote['amount']} دج',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF193A63)),
                        )),
                        Chip(label: Text(expired ? (_fr ? 'Expired' : 'منتهي') : _status(status))),
                      ]),
                      if ((quote['note']?.toString() ?? '').trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(quote['note'].toString(), style: const TextStyle(height: 1.4)),
                        ),
                      if (expires != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _fr ? 'Valid until ${expires.day}/${expires.month}/${expires.year}' : 'صالح إلى غاية ${expires.day}/${expires.month}/${expires.year}',
                            style: const TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                        ),
                      if (!widget.isArtisan && status == 'pending' && !expired && ! _quotes.any((other) => other['status'] == 'accepted')) ...[
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(child: OutlinedButton(
                            onPressed: _busy ? null : () => _changeStatus(quote, 'rejected'),
                            child: Text(_fr ? 'Reject' : 'رفض'),
                          )),
                          const SizedBox(width: 8),
                          Expanded(child: FilledButton(
                            onPressed: _busy ? null : () => _changeStatus(quote, 'accepted'),
                            child: Text(_fr ? 'Accept' : 'قبول'),
                          )),
                        ]),
                      ],
                      if (widget.isArtisan && status == 'pending' && !expired)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: _busy ? null : () => _changeStatus(quote, 'withdrawn'),
                            child: Text(_fr ? 'Withdraw quote' : 'سحب العرض'),
                          ),
                        ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
