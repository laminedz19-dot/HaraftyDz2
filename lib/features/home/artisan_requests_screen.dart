import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import 'conversation_screen.dart';
import 'service_quotes_panel.dart';
import 'service_bookings_panel.dart';

class ArtisanRequestsScreen extends StatefulWidget {
  const ArtisanRequestsScreen({super.key, required this.onLocaleChanged});
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<ArtisanRequestsScreen> createState() => _ArtisanRequestsScreenState();
}

class _ArtisanRequestsScreenState extends State<ArtisanRequestsScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _requests = [];
  bool _loading = true;
  bool _updating = false;
  String? _error;
  int _loadRevision = 0;
  String _filter = 'all';
  StreamSubscription<AuthState>? _authSubscription;
  String? _sessionUserId;
  bool get _fr => AppText.isFrench(context);

  String _shortId(dynamic value) {
    final id = value?.toString() ?? '';
    return id.length <= 8 ? id : id.substring(0, 8);
  }

  @override
  void initState() {
    super.initState();
    _sessionUserId = _client.auth.currentUser?.id;
    _load();
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      final nextUserId = state.session?.user.id;
      if (nextUserId == _sessionUserId) return;
      _sessionUserId = nextUserId;
      _handleSessionChanged(nextUserId);
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _handleSessionChanged(String? userId) async {
    if (!mounted) return;
    setState(() {
      _requests = [];
      _loading = true;
      _updating = false;
      _error = null;
    });
    await _loadForUser(userId);
  }

  Future<void> _load() => _loadForUser(_client.auth.currentUser?.id);

  Future<void> _loadForUser(String? userId) async {
    if (!mounted) return;
    final revision = ++_loadRevision;
    if (userId == null) {
      setState(() {
        _requests = [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client.from('service_requests')
          .select('id,customer_id,description,status,proposed_at,created_at,commune_id')
          .eq('artisan_id', userId)
          .order('created_at', ascending: false);
      if (!mounted ||
          _client.auth.currentUser?.id != userId ||
          _sessionUserId != userId ||
          revision != _loadRevision) return;
      setState(() {
        _requests = rows.cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (_) {
      if (!mounted ||
          _client.auth.currentUser?.id != userId ||
          _sessionUserId != userId ||
          revision != _loadRevision) return;
      setState(() {
        _loading = false;
        _error = _fr ? 'Impossible de charger les demandes.' : 'تعذّر تحميل الطلبات. حاول مجدداً.';
      });
    }
  }

  Future<void> _changeStatus(Map<String, dynamic> request, String status) async {
    final current = request['status']?.toString() ?? '';
    final allowed = (current == 'pending' && (status == 'accepted' || status == 'rejected')) ||
        (current == 'accepted' && status == 'completed');
    if (!allowed) return;

    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId != _sessionUserId) return;
    setState(() => _updating = true);
    try {
      final updated = await _client
          .from('service_requests')
          .update({'status': status})
          .eq('id', request['id'])
          .eq('artisan_id', userId)
          .eq('status', current)
          .select('id');
      if (updated.isEmpty) {
        throw StateError('Request status changed before this update.');
      }
      if (!mounted || _client.auth.currentUser?.id != userId) return;
      await _loadForUser(userId);
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == userId) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'Mise à jour impossible. Actualisez la liste et réessayez.'
              : 'تعذّر تحديث الطلب؛ حدّث القائمة وحاول مجدداً.'),
        ));
        await _loadForUser(userId);
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  String _statusLabel(String status) {
    if (_fr) {
      switch (status) {
        case 'pending': return 'En attente';
        case 'accepted': return 'Acceptée';
        case 'rejected': return 'Refusée';
        case 'completed': return 'Terminée';
        case 'cancelled': return 'Annulée';
        default: return status;
      }
    }
    switch (status) {
      case 'pending': return 'قيد الانتظار';
      case 'accepted': return 'مقبولة';
      case 'rejected': return 'مرفوضة';
      case 'completed': return 'مكتملة';
      case 'cancelled': return 'ملغاة';
      default: return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    final filtered = _requests.where((r) => _filter == 'all' || r['status'] == _filter).toList();
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(fr ? 'Demandes reçues' : 'الطلبات الواردة'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            TextButton(onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')), child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white))),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      _filterChip(fr ? 'Toutes' : 'الكل', 'all'),
                      _filterChip(fr ? 'En attente' : 'قيد الانتظار', 'pending'),
                      _filterChip(fr ? 'Acceptées' : 'مقبولة', 'accepted'),
                      _filterChip(fr ? 'Refusées' : 'مرفوضة', 'rejected'),
                      _filterChip(fr ? 'Terminées' : 'مكتملة', 'completed'),
                    ]),
                  ),
                ),
                if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: filtered.isEmpty
                        ? ListView(children: [
                            const SizedBox(height: 90),
                            const Icon(Icons.inbox_outlined, size: 58, color: Color(0xFF193A63)),
                            const SizedBox(height: 12),
                            Center(child: Text(fr ? 'Aucune demande dans cette catégorie.' : 'لا توجد طلبات في هذا التصنيف.')),
                          ])
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final request = filtered[index];
                              final status = request['status']?.toString() ?? 'pending';
                              final date = DateTime.tryParse(request['created_at']?.toString() ?? '')?.toLocal();
                              final dateText = date == null ? '' : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Expanded(child: Text(fr ? 'Demande #${_shortId(request['id'])}' : 'طلب رقم ${_shortId(request['id'])}', style: const TextStyle(fontWeight: FontWeight.bold))),
                                      Chip(label: Text(_statusLabel(status))),
                                    ]),
                                    if (dateText.isNotEmpty) Text(dateText, style: const TextStyle(color: Colors.black54, fontSize: 12)),
                                    const SizedBox(height: 10),
                                    Text(request['description'].toString(), style: const TextStyle(height: 1.5)),
                                    if (request['proposed_at'] != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          () {
                                            final appointment = DateTime.tryParse(request['proposed_at'].toString())?.toLocal();
                                            if (appointment == null) return '';
                                            final day = appointment.day.toString().padLeft(2, '0');
                                            final month = appointment.month.toString().padLeft(2, '0');
                                            final hour = appointment.hour.toString().padLeft(2, '0');
                                            final minute = appointment.minute.toString().padLeft(2, '0');
                                            return fr
                                                ? 'Suggested appointment: $day/$month/${appointment.year} · $hour:$minute'
                                                : 'الموعد المقترح: $day/$month/${appointment.year} · $hour:$minute';
                                          }(),
                                          style: const TextStyle(color: Color(0xFF193A63), fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ServiceQuotesPanel(
                                      requestId: request['id'].toString(),
                                      isArtisan: true,
                                      requestPending: status == 'pending',
                                    ),
                                    ServiceBookingsPanel(
                                      requestId: request['id'].toString(),
                                      isArtisan: true,
                                      requestStatus: status,
                                    ),
                                    const SizedBox(height: 10),
                                    Align(
                                      alignment: AlignmentDirectional.centerStart,
                                      child: OutlinedButton.icon(
                                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                          builder: (_) => ConversationScreen(
                                            requestId: request['id'].toString(),
                                            title: fr ? 'Chat with customer' : 'محادثة مع الزبون',
                                            onLocaleChanged: widget.onLocaleChanged,
                                          ),
                                        )),
                                        icon: const Icon(Icons.chat_bubble_outline_rounded),
                                        label: Text(fr ? 'Open conversation' : 'فتح المحادثة'),
                                      ),
                                    ),
                                    if (status == 'pending') ...[
                                      const SizedBox(height: 14),
                                      Row(children: [
                                        Expanded(child: OutlinedButton.icon(
                                          onPressed: _updating ? null : () => _changeStatus(request, 'rejected'),
                                          icon: const Icon(Icons.close),
                                          label: Text(fr ? 'Refuser' : 'رفض'),
                                        )),
                                        const SizedBox(width: 10),
                                        Expanded(child: FilledButton.icon(
                                          onPressed: _updating ? null : () => _changeStatus(request, 'accepted'),
                                          icon: const Icon(Icons.check),
                                          label: Text(fr ? 'Accepter' : 'قبول'),
                                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                                        )),
                                      ]),
                                    ] else if (status == 'accepted') ...[
                                      const SizedBox(height: 14),
                                      SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.icon(
                                          onPressed: _updating ? null : () => _changeStatus(request, 'completed'),
                                          icon: const Icon(Icons.task_alt_rounded),
                                          label: Text(fr ? 'Marquer comme terminée' : 'تأكيد إتمام الخدمة'),
                                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                                        ),
                                      ),
                                    ],
                                  ]),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ]),
      ),
    );
  }

  Widget _filterChip(String label, String value) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: ChoiceChip(label: Text(label), selected: _filter == value, onSelected: (_) => setState(() => _filter = value)),
  );
}
