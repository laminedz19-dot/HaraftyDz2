import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

/// Appointment requests attached to an accepted service request.
/// Database triggers remain the source of truth for availability and overlap.
class ServiceBookingsPanel extends StatefulWidget {
  const ServiceBookingsPanel({
    super.key,
    required this.requestId,
    required this.isArtisan,
    required this.requestStatus,
    this.artisanId,
  });

  final String requestId;
  final bool isArtisan;
  final String requestStatus;
  final String? artisanId;

  @override
  State<ServiceBookingsPanel> createState() => _ServiceBookingsPanelState();
}

class _ServiceBookingsPanelState extends State<ServiceBookingsPanel> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _bookings = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  int _loadRevision = 0;
  int _sessionRevision = 0;
  String? _activeUserId;
  late final StreamSubscription<AuthState> _authSubscription;

  bool get _fr => AppText.isFrench(context);
  bool get _canRequest => !widget.isArtisan &&
      widget.artisanId != null &&
      (widget.requestStatus == 'accepted' || widget.requestStatus == 'in_progress');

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
        _bookings = [];
        _loading = true;
        _busy = false;
        _error = null;
      });
      _load();
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant ServiceBookingsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.requestStatus != widget.requestStatus ||
        oldWidget.requestId != widget.requestId ||
        oldWidget.artisanId != widget.artisanId ||
        oldWidget.isArtisan != widget.isArtisan) {
      _load();
    }
  }

  Future<void> _load() async {
    final userId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    final requestId = widget.requestId;
    final revision = ++_loadRevision;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _bookings = [];
          _loading = false;
          _error = null;
        });
      }
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client
          .from('service_bookings')
          .select('id,request_id,customer_id,artisan_id,starts_at,ends_at,status,expires_at,created_at')
          .eq('request_id', requestId)
          .order('starts_at');
      if (!mounted ||
          _client.auth.currentUser?.id != userId ||
          sessionRevision != _sessionRevision ||
          widget.requestId != requestId ||
          revision != _loadRevision) return;
      setState(() {
        _bookings = rows.cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (_) {
      if (!mounted ||
          _client.auth.currentUser?.id != userId ||
          sessionRevision != _sessionRevision ||
          widget.requestId != requestId ||
          revision != _loadRevision) return;
      setState(() {
        _loading = false;
        _error = _fr
            ? 'Bookings are not available yet. Please try again later.'
            : 'الحجز غير متاح حالياً. حاول مرة أخرى لاحقاً.';
      });
    }
  }

  String _dateTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final h = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    return '$d/$m/${date.year} · $h:$min';
  }

  String _status(String value, {bool expired = false}) {
    if (expired) return _fr ? 'Expired' : 'انتهت المهلة';
    if (_fr) {
      switch (value) {
        case 'pending': return 'Awaiting artisan';
        case 'confirmed': return 'Confirmed';
        case 'rejected': return 'Rejected';
        case 'cancelled': return 'Cancelled';
        case 'completed': return 'Completed';
      }
    }
    switch (value) {
      case 'pending': return 'بانتظار موافقة الحرفي';
      case 'confirmed': return 'مؤكد';
      case 'rejected': return 'مرفوض';
      case 'cancelled': return 'ملغى';
      case 'completed': return 'مكتمل';
      default: return value;
    }
  }

  Future<void> _requestBooking() async {
    final user = _client.auth.currentUser;
    final sessionRevision = _sessionRevision;
    final requestId = widget.requestId;
    final artisanId = widget.artisanId;
    if (user == null || !_canRequest || artisanId == null || _busy) return;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final date = await showDatePicker(
      context: context,
      initialDate: tomorrow,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
      helpText: _fr ? 'Choose appointment day' : 'اختر يوم الموعد',
    );
    if (date == null || !_bookingContextIsCurrent(user.id, requestId, artisanId)) return;

    final start = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: _fr ? 'Appointment start' : 'وقت بداية الموعد',
    );
    if (start == null || !_bookingContextIsCurrent(user.id, requestId, artisanId)) return;

    final suggestedEnd = DateTime(date.year, date.month, date.day, start.hour + 1, start.minute);
    final end = await showTimePicker(
      context: context,
      initialTime: suggestedEnd.day != date.day
          ? const TimeOfDay(hour: 23, minute: 59)
          : TimeOfDay(hour: suggestedEnd.hour, minute: suggestedEnd.minute),
      helpText: _fr ? 'Appointment end' : 'وقت نهاية الموعد',
    );
    if (end == null || !_bookingContextIsCurrent(user.id, requestId, artisanId)) return;

    final startAt = DateTime(date.year, date.month, date.day, start.hour, start.minute);
    final endAt = DateTime(date.year, date.month, date.day, end.hour, end.minute);
    if (!endAt.isAfter(startAt) || !startAt.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_fr
            ? 'Choose a future time and an end after the start.'
            : 'اختر وقتاً مستقبلياً واجعل النهاية بعد البداية.'),
      ));
      return;
    }

    if (!_bookingContextIsCurrent(user.id, requestId, artisanId)) return;
    setState(() => _busy = true);
    try {
      await _client.from('service_bookings').insert({
        'request_id': requestId,
        'customer_id': user.id,
        'artisan_id': artisanId,
        'starts_at': startAt.toUtc().toIso8601String(),
        'ends_at': endAt.toUtc().toIso8601String(),
        'status': 'pending',
      });
      if (_bookingContextIsCurrent(user.id, requestId, artisanId)) {
        await _load();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'Appointment request sent. It is not confirmed yet.'
              : 'تم إرسال طلب الموعد. لم يتم تأكيده بعد.'),
        ));
      }
    } catch (_) {
      if (_bookingContextIsCurrent(user.id, requestId, artisanId)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'Could not request this time. Check the artisan hours or choose another time.'
              : 'تعذّر طلب هذا الموعد. تحقق من أوقات عمل الحرفي أو اختر وقتاً آخر.'),
        ));
        await _load();
      }
    } finally {
      if (mounted &&
          sessionRevision == _sessionRevision &&
          _client.auth.currentUser?.id == user.id) {
        setState(() => _busy = false);
      }
    }
  }

  bool _bookingContextIsCurrent(String userId, String requestId, String artisanId) =>
      mounted &&
      _client.auth.currentUser?.id == userId &&
      widget.requestId == requestId &&
      widget.artisanId == artisanId &&
      _canRequest;

  Future<void> _changeStatus(Map<String, dynamic> booking, String status) async {
    final user = _client.auth.currentUser;
    final sessionRevision = _sessionRevision;
    final requestId = widget.requestId;
    if (user == null || _busy || booking['request_id']?.toString() != requestId) return;
    setState(() => _busy = true);
    try {
      final rows = await _client.from('service_bookings')
          .update({'status': status})
          .eq('id', booking['id'])
          .eq('request_id', requestId)
          .eq('status', booking['status'])
          .select('id');
      if (rows.isEmpty) throw StateError('Booking status has changed.');
      if (mounted && _client.auth.currentUser?.id == user.id && widget.requestId == requestId) await _load();
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == user.id && widget.requestId == requestId) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'The booking could not be updated. Refresh and try again.'
              : 'تعذّر تحديث الحجز. حدّث القائمة وحاول مجدداً.'),
        ));
        await _load();
      }
    } finally {
      if (mounted &&
          sessionRevision == _sessionRevision &&
          _client.auth.currentUser?.id == user.id &&
          widget.requestId == requestId) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.requestStatus != 'accepted' &&
        widget.requestStatus != 'in_progress' &&
        _bookings.isEmpty) {
      return const SizedBox.shrink();
    }
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.event_available_outlined, color: Color(0xFF193A63)),
            const SizedBox(width: 8),
            Expanded(child: Text(
              _fr ? 'Appointments' : 'المواعيد',
              style: const TextStyle(fontWeight: FontWeight.bold),
            )),
            if (_canRequest)
              TextButton.icon(
                onPressed: _busy || _loading ? null : _requestBooking,
                icon: const Icon(Icons.add),
                label: Text(_fr ? 'Request' : 'طلب موعد'),
              ),
            IconButton(
              tooltip: _fr ? 'Refresh' : 'تحديث',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh, size: 20),
            ),
          ]),
          if (_loading)
            const LinearProgressIndicator()
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.deepOrange))
          else if (_bookings.isEmpty)
            Text(
              _fr ? 'No appointment requests yet.' : 'لا توجد طلبات مواعيد بعد.',
              style: const TextStyle(color: Colors.black54),
            )
          else
            ..._bookings.map((booking) {
              final status = booking['status']?.toString() ?? 'pending';
              final expires = DateTime.tryParse(booking['expires_at']?.toString() ?? '');
              final expired = status == 'pending' && expires != null && expires.isBefore(DateTime.now().toUtc());
              final canCancel = status == 'pending' || status == 'confirmed';
              return Container(
                margin: const EdgeInsets.only(top: 9),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F6FA),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(
                      _dateTime(booking['starts_at']),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    )),
                    Chip(label: Text(_status(status, expired: expired))),
                  ]),
                  Text(
                    '${_fr ? 'Until' : 'إلى'} ${_dateTime(booking['ends_at'])}',
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  if (widget.isArtisan && status == 'pending' && !expired) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: OutlinedButton(
                        onPressed: _busy ? null : () => _changeStatus(booking, 'rejected'),
                        child: Text(_fr ? 'Reject' : 'رفض'),
                      )),
                      const SizedBox(width: 8),
                      Expanded(child: FilledButton(
                        onPressed: _busy ? null : () => _changeStatus(booking, 'confirmed'),
                        child: Text(_fr ? 'Confirm' : 'تأكيد الموعد'),
                      )),
                    ]),
                  ],
                  if (widget.isArtisan && status == 'confirmed')
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: _busy ? null : () => _changeStatus(booking, 'completed'),
                        child: Text(_fr ? 'Mark completed' : 'تأكيد إتمام الموعد'),
                      ),
                    ),
                  if (canCancel && !expired)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: _busy ? null : () => _changeStatus(booking, 'cancelled'),
                        style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
                        child: Text(_fr ? 'Cancel appointment' : 'إلغاء الموعد'),
                      ),
                    ),
                ]),
              );
            }),
          if (!_loading && _error == null && _bookings.any((b) => b['status'] == 'pending'))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _fr
                    ? 'A pending request expires after 24 hours and is not a confirmed appointment.'
                    : 'ينتهي طلب الموعد بعد 24 ساعة إذا لم يرد الحرفي، ولا يُعد حجزاً مؤكداً قبل الموافقة.',
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ),
        ]),
      ),
    );
  }
}
