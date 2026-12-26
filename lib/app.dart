import 'package:material_ui/material_ui.dart';
import 'core/app_config.dart';
import 'features/auth/auth_gate.dart';

class HaraftyApp extends StatefulWidget {
  const HaraftyApp({super.key});
  @override
  State<HaraftyApp> createState() => _HaraftyAppState();
}

class _HaraftyAppState extends State<HaraftyApp> {
  Locale _locale = const Locale('ar');
  void _setLocale(Locale locale) => setState(() => _locale = locale);

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'حرفتي DZ',
    debugShowCheckedModeBanner: false,
    locale: _locale,
    supportedLocales: const [Locale('ar'), Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B55)),
      scaffoldBackgroundColor: const Color(0xFFF7F9F8),
      appBarTheme: const AppBarTheme(centerTitle: false),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.symmetric(vertical: 6),
      ),
    ),
    home: AppConfig.isConfigured
        ? AuthGate(onLocaleChanged: _setLocale)
        : const _ConfigurationScreen(),
  );
}

class _ConfigurationScreen extends StatelessWidget {
  const _ConfigurationScreen();
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: Center(
        child: const Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.handyman_outlined, size: 64),
                const SizedBox(height: 16),
                const Text('حرفتي DZ', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text(
                  'لإعداد التطبيق، مرّر SUPABASE_URL وSUPABASE_PUBLISHABLE_KEY عند تشغيل Flutter. لا تضع مفتاح service_role داخل التطبيق.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
