import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

class CustomerRequestsScreen extends StatefulWidget {
  const CustomerRequestsScreen({super.key, required this.onLocaleChanged});

  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<CustomerRequestsScreen> createState() => _CustomerRequestsScreenState();
}

class _CustomerRequestsScreenState extends State<CustomerRequestsScreen> {
  final _client = Supabase.instance.client;
  late Future<List<dynamic>> _requestsFuture;
  bool get _fr => AppText.isFrench(context);

  @override
  void initState() {
    super.initState();
    _requestsFuture = _load();
  }

  Future<List<dynamic>> _load() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];
    return await _client
        .from('service_requests')
        .select('id,artisan_id,description,status,proposed_at,created_at')
        .eq('customer_id', user.id)
        .order('created_at', ascending: false);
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
        return const Color(0xFF0E5A41);
      case 'rejected':
      case 'cancelled':
        return Colors.red.shade700;
      default:
        return Colors.orange.shade800;
    }
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F6F0),
        appBar: AppBar(
          title: Text(fr ? 'My requests' : 'طلباتي'),
          backgroundColor: const Color(0xFF0E5A41),
          foregroundColor: Colors.white,
          actions: [
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: FutureBuilder<List<dynamic>>(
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
                    const Icon(Icons.inbox_outlined, size: 58, color: Color(0xFF0E5A41)),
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
                          Expanded(child: Text(fr ? 'Request #${row['id'].toString().substring(0, 8)}' : 'طلب رقم ${row['id'].toString().substring(0, 8)}', style: const TextStyle(fontWeight: FontWeight.bold))),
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
                          Text(fr ? 'Suggested date: ${_date(row['proposed_at'])}' : 'التاريخ المقترح: ${_date(row['proposed_at'])}', style: const TextStyle(color: Colors.black54)),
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
