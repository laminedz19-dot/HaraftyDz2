import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B55)),
      scaffoldBackgroundColor: const Color(0xFFF7F9F8),
      appBarTheme: const AppBarTheme(centerTitle: false),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.symmetric(vertical: 6)),
    ),
    home: AppConfig.isConfigured
        ? AuthGate(onLocaleChanged: _setLocale)
        : const _ConfigurationScreen(),
  );
}

class _ConfigurationScreen extends StatelessWidget {
  const _ConfigurationScreen();
  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.handyman_outlined, size: 64),
                SizedBox(height: 16),
                Text('حرفتي DZ', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                SizedBox(height: 12),
                Text(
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
