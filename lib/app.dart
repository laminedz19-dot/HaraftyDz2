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
  bool _showSplash = true;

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
    home: _showSplash
        ? HaraftySplashScreen(
            onFinished: () => setState(() => _showSplash = false),
          )
        : AppConfig.isConfigured
            ? AuthGate(onLocaleChanged: _setLocale)
            : const _ConfigurationScreen(),
  );
}

class HaraftySplashScreen extends StatefulWidget {
  const HaraftySplashScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<HaraftySplashScreen> createState() => _HaraftySplashScreenState();
}

class _HaraftySplashScreenState extends State<HaraftySplashScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFFF9FAFC),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 300,
                      maxHeight: 300,
                    ),
                    child: Image.asset(
                      'assets/images/harafty_dz_icon.webp',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.handyman_rounded,
                        size: 150,
                        color: Color(0xFF092D5C),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'برمجة راهم محمد لمين',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF092D5C),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  '2026-2027',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: Color(0xFFF07800),
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ConfigurationScreen extends StatelessWidget {
  const _ConfigurationScreen();

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: Center(
        child: Padding(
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
