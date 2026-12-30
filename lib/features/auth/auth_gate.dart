import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import '../home/customer_directory_screen.dart';
import '../home/artisan_profile_screen.dart';
import '../home/role_home_screen.dart';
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
  bool _guestBrowsing = false;
  int _authRevision = 0;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
      setState(() {
        // Keep the recovery screen mounted while Supabase emits userUpdated
        // after a successful password change. Leave recovery only on sign-out;
        // PasswordRecoveryScreen also completes the flow explicitly.
        if (state.event == AuthChangeEvent.passwordRecovery) {
          _passwordRecovery = true;
        } else if (state.event == AuthChangeEvent.signedOut) {
          _passwordRecovery = false;
        }
        _authRevision++;
      });
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<String> _loadRole(String userId) async {
    final rows = await _client
        .from('user_roles')
        .select('role')
        .eq('user_id', userId);
    final roles = rows
        .map((row) => row['role']?.toString() ?? '')
        .where((role) => role.isNotEmpty)
        .toSet();
    // Prefer the most privileged assigned role when an account has more than one.
    for (final role in ['admin', 'moderator', 'artisan', 'customer']) {
      if (roles.contains(role)) return role;
    }
    return 'customer';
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
      if (_guestBrowsing) {
        return CustomerDirectoryScreen(
          isGuest: true,
          onLocaleChanged: widget.onLocaleChanged,
          onRequireSignIn: () => setState(() => _guestBrowsing = false),
        );
      }
      return SignInScreen(
        onLocaleChanged: widget.onLocaleChanged,
        onBrowseGuest: () => setState(() => _guestBrowsing = true),
      );
    }

    return FutureBuilder<String>(
      key: ValueKey('${user.id}-$_authRevision'),
      future: _loadRole(user.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final isFrench = AppText.isFrench(context);
          return _RoleLoadingScreen(
            message: isFrench
                ? 'Impossible de charger votre espace. Vérifiez votre connexion.'
                : 'تعذّر تحميل فضائك. تحقق من اتصال الإنترنت.',
            onRetry: () => setState(() => _authRevision++),
            onSignOut: () => _client.auth.signOut(),
          );
        }
        if (!snapshot.hasData) {
          return const _RoleLoadingScreen();
        }
        final role = snapshot.data!;
        if (role == 'customer') {
          return CustomerDirectoryScreen(
            onLocaleChanged: widget.onLocaleChanged,
            onRoleChanged: () {
              if (mounted) setState(() => _authRevision++);
            },
          );
        }
        if (role == 'artisan') {
          return ArtisanProfileScreen(
            displayName: user.userMetadata?['full_name']?.toString() ??
                user.email ??
                'حرفي حرفتي',
            onLocaleChanged: widget.onLocaleChanged,
          );
        }
        return RoleHomeScreen(
          role: role,
          displayName: user.userMetadata?['full_name']?.toString() ??
              user.email ??
              'مستخدم حرفتي',
          onLocaleChanged: widget.onLocaleChanged,
        );
      },
    );
  }
}

class _RoleLoadingScreen extends StatelessWidget {
  const _RoleLoadingScreen({this.message, this.onRetry, this.onSignOut});

  final String? message;
  final VoidCallback? onRetry;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message == null)
                  const CircularProgressIndicator()
                else
                  const Icon(Icons.cloud_off_outlined,
                      size: 48, color: Color(0xFF193A63)),
                const SizedBox(height: 18),
                Text(
                  message ?? 'جارٍ تحميل فضائك...',
                  textAlign: TextAlign.center,
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
                if (onSignOut != null)
                  TextButton(
                    onPressed: onSignOut,
                    child: const Text('تسجيل الخروج'),
                  ),
              ],
            ),
          ),
        ),
      );
}
