import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';
import '../directory/artisan_directory_screen.dart';

class CustomerHome extends StatelessWidget {
  const CustomerHome({super.key, required this.onLocaleChanged, required this.onRoleChanged});
  final ValueChanged<Locale> onLocaleChanged;
  final VoidCallback onRoleChanged;

  Future<void> _becomeArtisan(BuildContext context) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      await client.from('artisan_profiles').upsert({'user_id': user.id}, onConflict: 'user_id');
      onRoleChanged();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر إتمام العملية. تحقق من اتصالك وحاول مجدداً.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('حرفتي DZ'),
        actions: [
          IconButton(
            tooltip: fr ? 'العربية' : 'Français',
            onPressed: () => onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
            icon: const Icon(Icons.language),
          ),
          IconButton(
            tooltip: fr ? 'Déconnexion' : 'تسجيل الخروج',
            onPressed: () => Supabase.instance.client.auth.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(fr ? 'Des artisans de confiance, près de vous.' : 'اعثر على الحرفي المناسب بالقرب منك.',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(fr ? 'Parcourez les profils et contactez directement les artisans.'
            : 'تصفح ملفات الحرفيين وتعرّف على خدماتهم وطرق التواصل معهم.'),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.search)),
              title: Text(fr ? 'Explorer les artisans' : 'استكشف الحرفيين'),
              subtitle: Text(fr ? 'Recherche par nom et localisation' : 'ابحث بالاسم والولاية والبلدية'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ArtisanDirectoryScreen(onLocaleChanged: onLocaleChanged),
              )),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.storefront_outlined)),
              title: Text(fr ? 'Créer un profil artisan' : 'سجّل كحرفي'),
              subtitle: Text(fr ? 'Présentez vos services sur Harafty DZ' : 'أنشئ ملفك واعرض خدماتك للحرفاء'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _becomeArtisan(context),
            ),
          ),
        ],
      ),
    );
  }
}
