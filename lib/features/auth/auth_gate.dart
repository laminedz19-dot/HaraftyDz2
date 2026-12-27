import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';
import '../admin/admin_home.dart';
import '../artisan/artisan_home.dart';
import '../customer/customer_home.dart';
import 'sign_in_screen.dart';
import 'password_recovery_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.onLocaleChanged});
  final ValueChanged<Locale> onLocaleChanged;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _subscription;
  bool _loading = true;
  String? _role;
  String? _error;
  bool _passwordRecovery = false;
  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _subscription = _client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery && mounted) {
        setState(() => _passwordRecovery = true);
      } else if (state.event == AuthChangeEvent.signedIn || state.event == AuthChangeEvent.signedOut) {
        _refresh();
      }
    });
    _refresh();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_passwordRecovery) return;
    final user = _client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() { _role = null; _error = null; _loading = false; });
      }
      return;
    }
    if (mounted) setState(() => _loading = true);
    try {
      final name = user.userMetadata?['full_name'] ??
          user.userMetadata?['name'] ?? user.phone ?? user.email ?? 'مستخدم حرفتي';
      await _client.from('profiles').upsert({
        'id': user.id,
        'display_name': name.toString(),
      }, onConflict: 'id');
      final rows = await _client.from('user_roles').select('role').eq('user_id', user.id);
      final roles = rows.map((row) => row['role'].toString()).toSet();
      final role = roles.contains('admin') ? 'admin'
          : roles.contains('artisan') ? 'artisan' : 'customer';
      if (mounted) setState(() { _role = role; _error = null; _loading = false; });
    } catch (error) {
      if (mounted) setState(() { _error = 'تعذّر تحميل الحساب. تحقق من اتصال الإنترنت وحاول مجدداً.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_passwordRecovery) {
      return PasswordRecoveryScreen(onCompleted: () {
        if (mounted) setState(() => _passwordRecovery = false);
        _refresh();
      });
    }
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_client.auth.currentUser == null) {
      return SignInScreen(onLocaleChanged: widget.onLocaleChanged);
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppText.get(context, 'تعذر تحميل الحساب', 'Impossible de charger le compte')),
                const SizedBox(height: 8),
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _refresh,
                  child: Text(AppText.get(context, 'إعادة المحاولة', 'Réessayer')),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return switch (_role) {
      'admin' => AdminHome(onLocaleChanged: widget.onLocaleChanged),
      'artisan' => ArtisanHome(onLocaleChanged: widget.onLocaleChanged),
      _ => CustomerHome(onLocaleChanged: widget.onLocaleChanged, onRoleChanged: _refresh),
    };
  }
}
