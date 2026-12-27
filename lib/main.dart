import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HaraftyApp());
}

class HaraftyApp extends StatelessWidget {
  const HaraftyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF146B4A);
    const gold = Color(0xFFD6A84F);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'حرفتي DZ',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          primary: green,
          secondary: gold,
        ),
        fontFamily: 'Roboto',
      ),
      home: const WelcomeScreen(),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F8F5),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/harafty_dz_icon.webp',
                    width: 116,
                    height: 116,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        const Icon(Icons.handyman, size: 92, color: Color(0xFF146B4A)),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'حرفتي DZ',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF146B4A),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'منصة تجمع الحرفيين بالزبائن في الجزائر',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Color(0xFF59645E)),
                  ),
                  const SizedBox(height: 34),
                  const CircularProgressIndicator(color: Color(0xFF146B4A)),
                  const SizedBox(height: 14),
                  const Text('يتم تجهيز التطبيق', style: TextStyle(color: Color(0xFF59645E))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
