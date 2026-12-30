import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _reports = [];
  bool _loading = true;
  String? _error;
  String _filter = 'open';
  String? _updatingId;
  int _sessionRevision = 0;
  int _loadRevision = 0;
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
        _reports = [];
        _loading = nextUserId != null;
        _error = null;
        _updatingId = null;
      });
      if (nextUserId != null) _load();
    });
    _load();
  }

  Future<void> _load() async {
    final userId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    final revision = ++_loadRevision;
    if (userId == null) {
      if (mounted) setState(() { _reports = []; _loading = false; _error = null; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client
          .from('reports')
          .select('id,reporter_id,target_user_id,target_message_id,target_request_id,reason,details,status,created_at')
          .order('created_at', ascending: false)
          .limit(100);
      if (mounted &&
          _client.auth.currentUser?.id == userId &&
          sessionRevision == _sessionRevision &&
          revision == _loadRevision) {
        setState(() {
          _reports = rows.cast<Map<String, dynamic>>();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted &&
          _client.auth.currentUser?.id == userId &&
          sessionRevision == _sessionRevision &&
          revision == _loadRevision) setState(() {
        _loading = false;
        _error = _fr ? 'Impossible de charger les signalements. Vérifiez vos droits.' : 'تعذّر تحميل البلاغات. تحقق من صلاحيات المشرف.';
      });
    }
  }

  Future<void> _setStatus(Map<String, dynamic> report, String status) async {
    final userId = _client.auth.currentUser?.id;
    final sessionRevision = _sessionRevision;
    if (userId == null || report['id'] == null) return;
    final id = report['id'].toString();
    setState(() { _updatingId = id; _error = null; });
    try {
      final result = await _client.from('reports').update({
        'status': status,
        'resolved_by': status == 'resolved' || status == 'dismissed'
            ? userId
            : null,
        'resolved_at': status == 'resolved' || status == 'dismissed'
            ? DateTime.now().toUtc().toIso8601String()
            : null,
      }).eq('id', id)
          .inFilter('status', ['open', 'under_review'])
          .select('id');
      if (result.isEmpty) {
        throw StateError('Report was already updated by another moderator.');
      }
      if (mounted && _client.auth.currentUser?.id == userId && sessionRevision == _sessionRevision) await _load();
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == userId && sessionRevision == _sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Mise à jour impossible.' : 'تعذّر تحديث البلاغ.'),
        ));
      }
    } finally {
      if (mounted &&
          _client.auth.currentUser?.id == userId &&
          sessionRevision == _sessionRevision &&
          _updatingId == id) setState(() => _updatingId = null);
    }
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  String _shortId(dynamic value) {
    final id = value?.toString() ?? '';
    if (id.isEmpty) return '—';
    return id.length > 8 ? '${id.substring(0, 8)}…' : id;
  }

  String _reason(String value) {
    if (value == 'artisan_profile') {
      return _fr ? 'Artisan profile report' : 'بلاغ عن الملف المهني للحرفي';
    }
    return value;
  }

  String _status(String value) {
    if (_fr) {
      switch (value) {
        case 'open': return 'Ouvert';
        case 'under_review': return 'En examen';
        case 'resolved': return 'Résolu';
        case 'dismissed': return 'Classé';
      }
    }
    switch (value) {
      case 'open': return 'مفتوح';
      case 'under_review': return 'قيد المراجعة';
      case 'resolved': return 'تمت المعالجة';
      case 'dismissed': return 'مرفوض';
      default: return value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    final visible = _reports.where((item) => _filter == 'all' || item['status'] == _filter).toList();
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(fr ? 'Signalements' : 'إدارة البلاغات'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: fr ? 'Actualiser' : 'تحديث',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                _chip(fr ? 'Ouverts' : 'مفتوحة', 'open'),
                _chip(fr ? 'En examen' : 'قيد المراجعة', 'under_review'),
                _chip(fr ? 'Résolus' : 'معالجة', 'resolved'),
                _chip(fr ? 'Classés' : 'مرفوضة', 'dismissed'),
                _chip(fr ? 'Tous' : 'الكل', 'all'),
              ]),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: visible.isEmpty
                          ? ListView(children: [
                              const SizedBox(height: 100),
                              const Icon(Icons.inbox_outlined, size: 56, color: Color(0xFF193A63)),
                              const SizedBox(height: 12),
                              Center(child: Text(fr ? 'Aucun signalement dans cette catégorie.' : 'لا توجد بلاغات في هذا التصنيف.')),
                            ])
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                              itemCount: visible.length,
                              itemBuilder: (context, index) {
                                final report = visible[index];
                                final status = report['status'].toString();
                                final date = DateTime.tryParse(report['created_at'].toString())?.toLocal();
                                final dateLabel = date == null ? '' : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
                                final target = report['target_user_id']?.toString();
                                final isUpdating = _updatingId == report['id'].toString();
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(15),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Expanded(child: Text(
                                            fr ? 'Signalement #${_shortId(report['id'])}' : 'بلاغ #${_shortId(report['id'])}',
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          )),
                                          Chip(label: Text(_status(status))),
                                        ]),
                                        if (dateLabel.isNotEmpty)
                                          Text(dateLabel, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                        const SizedBox(height: 8),
                                        Text(_reason(report['reason']?.toString() ?? ''), style: const TextStyle(fontWeight: FontWeight.w600)),
                                        if ((report['details']?.toString() ?? '').trim().isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(report['details'].toString(), style: const TextStyle(height: 1.45)),
                                        ],
                                        if (target != null) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            fr ? 'Utilisateur concerné: ${_shortId(target)}' : 'المستخدم المعني: ${_shortId(target)}',
                                            style: const TextStyle(fontSize: 12, color: Colors.black54),
                                          ),
                                        ],
                                        if (status == 'open' || status == 'under_review') ...[
                                          const SizedBox(height: 12),
                                          Wrap(spacing: 8, runSpacing: 6, children: [
                                            OutlinedButton(
                                              onPressed: isUpdating ? null : () => _setStatus(report, 'under_review'),
                                              child: Text(fr ? 'Examiner' : 'قيد المراجعة'),
                                            ),
                                            FilledButton(
                                              onPressed: isUpdating ? null : () => _setStatus(report, 'resolved'),
                                              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                                              child: Text(fr ? 'Résoudre' : 'معالجة'),
                                            ),
                                            TextButton(
                                              onPressed: isUpdating ? null : () => _setStatus(report, 'dismissed'),
                                              child: Text(fr ? 'Classer' : 'رفض البلاغ'),
                                            ),
                                          ]),
                                          if (isUpdating)
                                            const LinearProgressIndicator(),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, String value) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 7),
        child: ChoiceChip(
          label: Text(label),
          selected: _filter == value,
          onSelected: (_) => setState(() => _filter = value),
        ),
      );
}
