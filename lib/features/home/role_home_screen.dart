import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

class RoleHomeScreen extends StatelessWidget {
  const RoleHomeScreen({
    super.key,
    required this.role,
    required this.displayName,
    required this.onLocaleChanged,
  });

  final String role;
  final String displayName;
  final ValueChanged<Locale> onLocaleChanged;

  String _title(bool fr) => switch (role) {
        'admin' => fr ? 'Administration' : 'فضاء المشرف',
        'moderator' => fr ? 'Modération' : 'فضاء المراقب',
        'artisan' => fr ? 'Espace artisan' : 'فضاء الحرفي',
        _ => fr ? 'Espace client' : 'فضاء الزبون',
      };

  String _description(bool fr) => switch (role) {
        'admin' => fr
            ? 'Gérez la plateforme et suivez son activité.'
            : 'إدارة المنصة ومتابعة نشاطها.',
        'moderator' => fr
            ? 'Suivez les contenus et les demandes à modérer.'
            : 'متابعة المحتوى والطلبات التي تحتاج إلى مراجعة.',
        'artisan' => fr
            ? 'Préparez votre profil professionnel et vos services.'
            : 'إعداد ملفك المهني وخدماتك وعرض أعمالك.',
        _ => fr
            ? 'Découvrez les artisans et les services disponibles près de chez vous.'
            : 'اكتشف الحرفيين والخدمات المتاحة بالقرب منك.',
      };

  IconData _icon() => switch (role) {
        'admin' => Icons.admin_panel_settings_outlined,
        'moderator' => Icons.fact_check_outlined,
        'artisan' => Icons.handyman_outlined,
        _ => Icons.search_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    final direction = fr ? TextDirection.ltr : TextDirection.rtl;
    return Directionality(
      textDirection: direction,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F6F0),
        appBar: AppBar(
          title: const Text('حرفتي DZ'),
          backgroundColor: const Color(0xFF0E5A41),
          foregroundColor: Colors.white,
          actions: [
            TextButton(
              onPressed: () => onLocaleChanged(
                fr ? const Locale('ar') : const Locale('fr'),
              ),
              child: Text(
                fr ? 'العربية' : 'Français',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF06291D), Color(0xFF0E5A41)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(_icon(), color: const Color(0xFFE7B64C), size: 42),
                    const SizedBox(height: 18),
                    Text(
                      _title(fr),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      displayName,
                      style: const TextStyle(
                        color: Color(0xFFE7B64C),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _description(fr),
                      style: const TextStyle(
                        color: Colors.white,
                        height: 1.6,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _ComingSoonCard(
                icon: _icon(),
                title: _title(fr),
                description: fr
                    ? 'Votre espace est identifié. Les fonctionnalités de ce profil seront activées dans les prochaines étapes.'
                    : 'تم تحديد نوع حسابك بنجاح. سيتم تفعيل وظائف هذا الفضاء في المراحل القادمة.',
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(fr ? 'Actualiser' : 'تحديث'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () async {
                  // Sign out is performed by the authenticated Supabase client.
                  await _signOut(context);
                },
                icon: const Icon(Icons.logout_rounded),
                label: Text(fr ? 'Se déconnecter' : 'تسجيل الخروج'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    await Supabase.instance.client.auth.signOut();
  }
}

class _ComingSoonCard extends StatelessWidget {
  const _ComingSoonCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE8E3D8)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: const Color(0xFF0E5A41)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(description, style: const TextStyle(height: 1.5)),
          ],
        ),
      );
}
