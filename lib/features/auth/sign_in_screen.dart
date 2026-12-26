import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.onLocaleChanged});
  final ValueChanged<Locale> onLocaleChanged;
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _message;
  SupabaseClient get _client => Supabase.instance.client;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    setState(() { _busy = true; _message = null; });
    try {
      await _client.auth.signInWithOtp(phone: _phone.text.trim());
      if (mounted) {
        setState(() {
          _codeSent = true;
          _message = AppText.get(context, 'تم إرسال رمز التحقق عبر SMS.', 'Code SMS envoyé.');
        });
      }
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    setState(() { _busy = true; _message = null; });
    try {
      await _client.auth.verifyOTP(
        phone: _phone.text.trim(), token: _code.text.trim(), type: OtpType.sms,
      );
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _googleSignIn() async {
    setState(() { _busy = true; _message = null; });
    try {
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'haraftydz://login-callback/',
      );
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.handyman_rounded, size: 68, color: Color(0xFF176B55)),
                  const SizedBox(height: 12),
                  Text('حرفتي DZ', textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(fr ? 'Trouvez un artisan près de chez vous.' : 'اكتشف الحرفيين والخدمات في ولايتك.', textAlign: TextAlign.center),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: fr ? 'Numéro de téléphone (+213...)' : 'رقم الهاتف (+213...)',
                      prefixIcon: const Icon(Icons.phone_outlined),
                    ),
                  ),
                  if (_codeSent) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(labelText: fr ? 'Code SMS' : 'رمز SMS'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : (_codeSent ? _verifyCode : _sendCode),
                    child: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_codeSent ? (fr ? 'Vérifier le code' : 'تأكيد الرمز') : (fr ? 'Recevoir un code SMS' : 'إرسال رمز SMS')),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _googleSignIn,
                    icon: const Icon(Icons.account_circle_outlined),
                    label: Text(fr ? 'Continuer avec Google' : 'المتابعة باستعمال Google'),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(_message!, textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 20),
                  TextButton(
                    onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
                    child: Text(fr ? 'العربية' : 'Français'),
                  ),
                  Text(
                    fr ? 'En continuant, vous acceptez les conditions d’utilisation et la politique de confidentialité.'
                      : 'بالمتابعة، أنت توافق على شروط الاستخدام وسياسة الخصوصية.',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall,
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
