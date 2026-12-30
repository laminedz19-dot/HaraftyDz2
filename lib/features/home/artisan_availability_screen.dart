import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/sticky_bottom_action.dart';

import '../../core/app_text.dart';

class ArtisanAvailabilityScreen extends StatefulWidget {
  const ArtisanAvailabilityScreen({super.key});

  @override
  State<ArtisanAvailabilityScreen> createState() => _ArtisanAvailabilityScreenState();
}

class _ArtisanAvailabilityScreenState extends State<ArtisanAvailabilityScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _slots = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;
  int _loadRevision = 0;
  String? _sessionUserId;
  StreamSubscription<AuthState>? _authSubscription;

  bool get _fr => AppText.isFrench(context);

  List<String> get _days => _fr
      ? const ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche']
      : const ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

  @override
  void initState() {
    super.initState();
    _sessionUserId = _client.auth.currentUser?.id;
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      final nextUserId = state.session?.user.id;
      if (nextUserId == _sessionUserId) return;
      _sessionUserId = nextUserId;
      _loadRevision++;
      if (!mounted) return;
      setState(() {
        _slots = [];
        _loading = nextUserId != null;
        _saving = false;
        _error = null;
      });
      if (nextUserId != null) _load();
    });
    _load();
  }

  Future<void> _load() async {
    final user = _client.auth.currentUser;
    final revision = ++_loadRevision;
    if (user == null) {
      if (mounted) setState(() { _slots = []; _loading = false; _error = null; });
      return;
    }
    _sessionUserId = user.id;
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client
          .from('artisan_availability_slots')
          .select('id,weekday,starts_at,ends_at,is_active')
          .eq('artisan_id', user.id)
          .order('weekday')
          .order('starts_at');
      if (!mounted || _client.auth.currentUser?.id != user.id || revision != _loadRevision) return;
      setState(() { _slots = rows.cast<Map<String, dynamic>>(); _loading = false; });
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == user.id && revision == _loadRevision) setState(() {
        _loading = false;
        _error = _fr ? 'Impossible de charger les horaires.' : 'تعذّر تحميل أوقات العمل.';
      });
    }
  }

  String _timeLabel(dynamic value) {
    final raw = value?.toString() ?? '';
    return raw.length >= 5 ? raw.substring(0, 5) : raw;
  }

  Future<void> _addSlot() async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    var weekday = 1;
    var start = const TimeOfDay(hour: 8, minute: 0);
    var end = const TimeOfDay(hour: 16, minute: 0);
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(_fr ? 'Add working hours' : 'إضافة أوقات العمل'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: weekday,
                decoration: InputDecoration(labelText: _fr ? 'Day' : 'اليوم'),
                items: List.generate(7, (index) => DropdownMenuItem(
                  value: index + 1,
                  child: Text(_days[index]),
                )),
                onChanged: (value) { if (value != null) refresh(() => weekday = value); },
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_fr ? 'Start' : 'من'),
                trailing: Text(start.format(context)),
                onTap: () async {
                  final value = await showTimePicker(context: context, initialTime: start);
                  if (value != null) refresh(() => start = value);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_fr ? 'End' : 'إلى'),
                trailing: Text(end.format(context)),
                onTap: () async {
                  final value = await showTimePicker(context: context, initialTime: end);
                  if (value != null) refresh(() => end = value);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_fr ? 'Cancel' : 'إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(_fr ? 'Add' : 'إضافة')),
          ],
        ),
      ),
    );
    if (accepted != true || !mounted || _client.auth.currentUser?.id != user.id) return;
    final startMinutes = start.hour * 60 + start.minute;
    final endMinutes = end.hour * 60 + end.minute;
    if (endMinutes <= startMinutes) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_fr ? 'End time must be after start time.' : 'يجب أن يكون وقت النهاية بعد وقت البداية.'),
      ));
      return;
    }
    String sqlTime(TimeOfDay value) =>
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}:00';
    setState(() => _saving = true);
    try {
      await _client.from('artisan_availability_slots').insert({
        'artisan_id': user.id,
        'weekday': weekday,
        'starts_at': sqlTime(start),
        'ends_at': sqlTime(end),
        'is_active': true,
      });
      if (mounted && _client.auth.currentUser?.id == user.id) {
        await _load();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Working hours added.' : 'تمت إضافة أوقات العمل.'),
        ));
      }
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == user.id) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Could not add this slot. Check for duplicates and try again.' : 'تعذّرت إضافة الفترة. تحقق من عدم تكرارها ثم أعد المحاولة.'),
        ));
      }
    } finally {
      if (mounted && _client.auth.currentUser?.id == user.id) setState(() => _saving = false);
    }
  }

  Future<void> _deleteSlot(Map<String, dynamic> slot) async {
    final user = _client.auth.currentUser;
    if (user == null || _saving) return;
    setState(() => _saving = true);
    try {
      await _client.from('artisan_availability_slots')
          .delete()
          .eq('id', slot['id'])
          .eq('artisan_id', user.id);
      if (mounted && _client.auth.currentUser?.id == user.id) await _load();
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == user.id) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to remove this time slot.' : 'تعذّر حذف هذه الفترة.'),
        ));
      }
    } finally {
      if (mounted && _client.auth.currentUser?.id == user.id) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _loadRevision++;
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(fr ? 'My availability' : 'أوقات عملي'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh)),
          ],
        ),

        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          fr
                              ? 'Set your recurring weekly working hours. Customers can use them as a guide when requesting an appointment; a slot is not a confirmed booking.'
                              : 'حدد أوقات عملك الأسبوعية المتكررة. يستعين بها الزبائن عند اقتراح موعد، لكنها لا تعني أن الحجز تأكد تلقائياً.',
                          style: const TextStyle(height: 1.5),
                        ),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_error!, style: const TextStyle(color: Colors.red)),
                      ),
                    for (var day = 1; day <= 7; day++)
                      Card(
                        margin: const EdgeInsets.only(top: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_days[day - 1], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 8),
                              ..._slots.where((slot) => slot['weekday'] == day).map((slot) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.access_time, color: Color(0xFF193A63)),
                                title: Text('${_timeLabel(slot['starts_at'])} – ${_timeLabel(slot['ends_at'])}'),
                                trailing: IconButton(
                                  tooltip: fr ? 'Remove' : 'حذف',
                                  onPressed: _saving ? null : () => _deleteSlot(slot),
                                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                ),
                              )),
                              if (!_slots.any((slot) => slot['weekday'] == day))
                                Text(fr ? 'No hours added' : 'لم تتم إضافة أوقات لهذا اليوم', style: const TextStyle(color: Colors.black54)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
        bottomNavigationBar: _loading
            ? null
            : StickyBottomAction(
                label: fr ? 'Add working hours' : 'إضافة فترة عمل',
                icon: Icons.add,
                loading: _saving,
                onPressed: _addSlot,
              ),
      ),
    );
  }
}
