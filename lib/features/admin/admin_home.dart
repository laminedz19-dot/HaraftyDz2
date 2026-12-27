import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';

class AdminHome extends StatefulWidget {
  const AdminHome({super.key, required this.onLocaleChanged});
  final ValueChanged<Locale> onLocaleChanged;
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  late Future<Map<String, dynamic>?> _metrics;
  @override
  void initState() {
    super.initState();
    _metrics = _loadMetrics();
  }

  Future<Map<String, dynamic>?> _loadMetrics() async =>
      await Supabase.instance.client.from('admin_subscription_metrics').select().maybeSingle();

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    final labels = <(String, String)>[
      (fr ? 'Artisans' : 'الحرفيون', 'total_artisans'),
      (fr ? 'Abonnements actifs' : 'اشتراكات سارية', 'active_paid_artisans'),
      (fr ? 'Reçus à vérifier' : 'وصولات قيد المراجعة', 'pending_receipts'),
      (fr ? 'Revenus approuvés (DZD)' : 'المداخيل المقبولة (دج)', 'approved_revenue_dzd'),
      (fr ? 'Vues des profils' : 'مشاهدات الملفات', 'total_profile_views'),
      (fr ? 'Clics de contact' : 'ضغطات الاتصال', 'total_contact_clicks'),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(fr ? 'Administration' : 'لوحة الإدارة'),
        actions: [
          IconButton(onPressed: () => setState(() => _metrics = _loadMetrics()), icon: const Icon(Icons.refresh)),
          IconButton(onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')), icon: const Icon(Icons.language)),
          IconButton(onPressed: () => Supabase.instance.client.auth.signOut(), icon: const Icon(Icons.logout)),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _metrics,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('تعذّر تحميل البيانات. حاول مجدداً.'));
          final data = snapshot.data ?? {};
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(fr ? 'Vue d’ensemble' : 'نظرة عامة', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, childAspectRatio: 1.55, crossAxisSpacing: 10, mainAxisSpacing: 10,
                ),
                itemCount: labels.length,
                itemBuilder: (context, index) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(data[labels[index].$2]?.toString() ?? '—',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(labels[index].$1, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(fr
                ? 'La validation des reçus, la gestion des tarifs et la vérification seront ajoutées dans les prochaines étapes.'
                : 'سيتم إضافة مراجعة الوصولات وإدارة الأسعار وتوثيق الحرفيين في المراحل القادمة.'),
            ],
          );
        },
      ),
    );
  }
}
