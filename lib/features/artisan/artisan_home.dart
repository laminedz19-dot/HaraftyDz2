import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';
import 'artisan_profile_screen.dart';
import 'artisan_services_screen.dart';
import 'artisan_portfolio_screen.dart';

class ArtisanHome extends StatefulWidget {
  const ArtisanHome({super.key, required this.onLocaleChanged});
  final ValueChanged<Locale> onLocaleChanged;
  @override
  State<ArtisanHome> createState() => _ArtisanHomeState();
}

class _ArtisanHomeState extends State<ArtisanHome> {
  late Future<List<Map<String, dynamic>>> _plans;
  @override
  void initState() {
    super.initState();
    _plans = _loadPlans();
  }

  Future<List<Map<String, dynamic>>> _loadPlans() async {
    final rows = await Supabase.instance.client.from('subscription_plans')
      .select('id,code,name_ar,name_fr,duration_months,price_dzd,is_active')
      .eq('is_active', true).order('duration_months');
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(fr ? 'Espace artisan' : 'فضاء الحرفي'),
        actions: [
          IconButton(onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')), icon: const Icon(Icons.language)),
          IconButton(onPressed: () => Supabase.instance.client.auth.signOut(), icon: const Icon(Icons.logout)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(fr ? 'Bienvenue dans votre espace.' : 'مرحباً بك في فضائك المهني.',
            style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(fr ? 'Votre profil sera visible lorsque votre abonnement sera actif.'
            : 'سيظهر ملفك في دليل الحرفيين عند تفعيل اشتراكك.'),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(fr ? 'Modifier mon profil' : 'تعديل ملفي المهني'),
              subtitle: Text(fr ? 'Nom, métier, expérience et localisation' : 'الاسم والحرفة والخبرة ومكان النشاط'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ArtisanProfileScreen()),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.design_services_outlined),
              title: Text(fr ? 'Gérer mes services' : 'إدارة خدماتي'),
              subtitle: Text(fr ? 'Prestations, descriptions et tarifs' : 'أضف خدماتك ووصفها وأسعارها'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ArtisanServicesScreen()),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(fr ? 'Mon portfolio' : 'معرض أعمالي'),
              subtitle: Text(fr ? 'Photos et vidéos de vos réalisations' : 'إضافة صور وفيديوهات لأعمالك'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ArtisanPortfolioScreen()),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(fr ? 'Abonnements disponibles' : 'خطط الاشتراك', style: Theme.of(context).textTheme.titleLarge),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _plans,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
              }
              if (snapshot.hasError) return Text('تعذّر تحميل البيانات. حاول مجدداً.');
              final plans = snapshot.data ?? [];
              if (plans.isEmpty) return Text(fr ? 'Aucune formule activée pour le moment.' : 'لم يتم تفعيل أي خطة اشتراك بعد.');
              return Column(
                children: plans.map((plan) => Card(
                  child: ListTile(
                    title: Text(fr ? plan['name_fr'].toString() : plan['name_ar'].toString()),
                    subtitle: Text(plan['duration_months'].toString() + (fr ? ' mois' : ' أشهر')),
                    trailing: Text(plan['price_dzd'] == null ? (fr ? 'Indisponible' : 'غير متاح') : "${plan['price_dzd']} دج"),
                  ),
                )).toList(),
              );
            },
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(fr ? 'Mes demandes d’abonnement' : 'طلبات اشتراكي'),
              subtitle: Text(fr ? 'Le dépôt du reçu sera disponible dans une prochaine étape.'
                : 'سيتم إضافة رفع الوصل ومتابعة الطلب في المرحلة القادمة.'),
            ),
          ),
        ],
      ),
    );
  }
}
