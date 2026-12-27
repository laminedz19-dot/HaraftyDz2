import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import 'password_recovery_screen.dart';
import 'sign_in_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.onLocaleChanged});

  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSubscription;
  bool _passwordRecovery = false;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
      setState(() {
        _passwordRecovery = state.event == AuthChangeEvent.passwordRecovery;
      });
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_passwordRecovery) {
      return PasswordRecoveryScreen(
        onCompleted: () {
          if (mounted) setState(() => _passwordRecovery = false);
        },
      );
    }

    final user = _client.auth.currentUser;
    if (user == null) {
      return SignInScreen(onLocaleChanged: widget.onLocaleChanged);
    }

    final isFrench = AppText.isFrench(context);
    final displayName = user.userMetadata?['full_name']?.toString() ??
        user.email ??
        (isFrench ? 'Utilisateur' : 'مستخدم حرفتي');

    return Directionality(
      textDirection: isFrench ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F6F0),
        appBar: AppBar(
          title: const Text('حرفتي DZ'),
          actions: [
            TextButton(
              onPressed: () => widget.onLocaleChanged(
                isFrench ? const Locale('ar') : const Locale('fr'),
              ),
              child: Text(isFrench ? 'العربية' : 'Français'),
            ),
          ],
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.handyman_rounded, size: 72,
                      color: Color(0xFF0E5A41)),
                  const SizedBox(height: 18),
                  Text(
                    isFrench ? 'Bienvenue' : 'مرحباً بك',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0E5A41),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(displayName, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => _client.auth.signOut(),
                    icon: const Icon(Icons.logout),
                    label: Text(isFrench ? 'Se déconnecter' : 'تسجيل الخروج'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
