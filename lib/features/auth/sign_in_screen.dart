import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';

const _emeraldDeep = Color(0xFF06291D);
const _emerald = Color(0xFF0E5A41);
const _gold = Color(0xFFE7B64C);
const _paper = Color(0xFFF8F6F0);

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.onLocaleChanged});
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _phone = TextEditingController();
  final _fullName = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  bool _createAccount = false;
  String? _message;
  bool _messageIsError = false;
  SupabaseClient get _client => Supabase.instance.client;

  @override
  void dispose() {
    _phone.dispose();
    _fullName.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final phone = _phone.text.trim();
    if (_createAccount && _fullName.text.trim().length < 3) {
      setState(() {
        _message = AppText.get(context, 'أدخل اسمك الكامل قبل إنشاء الحساب.', 'Saisissez votre nom complet avant de créer le compte.');
        _messageIsError = true;
      });
      return;
    }
    if (phone.isEmpty || !phone.startsWith('+')) {
      setState(() {
        _message = AppText.get(
          context,
          'أدخل رقم هاتفك بالصيغة الدولية، مثلاً +213...',
          'Saisissez votre numéro au format international, par exemple +213...',
        );
        _messageIsError = true;
      });
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await _client.auth.signInWithOtp(
        phone: phone,
        data: _createAccount ? {'full_name': _fullName.text.trim()} : null,
      );
      if (mounted) {
        setState(() {
          _codeSent = true;
          _message = AppText.get(context, 'تم إرسال رمز التحقق عبر SMS.', 'Code SMS envoyé.');
          _messageIsError = false;
        });
      }
    } catch (error) {
      if (mounted) setState(() { _message = error.toString(); _messageIsError = true; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    if (_code.text.trim().length < 4) {
      setState(() {
        _message = AppText.get(context, 'أدخل رمز التحقق الذي وصلك.', 'Saisissez le code de vérification reçu.');
        _messageIsError = true;
      });
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await _client.auth.verifyOTP(
        phone: _phone.text.trim(), token: _code.text.trim(), type: OtpType.sms,
      );
    } catch (error) {
      if (mounted) setState(() { _message = error.toString(); _messageIsError = true; });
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
      if (mounted) setState(() { _message = error.toString(); _messageIsError = true; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    final title = _codeSent
        ? (fr ? 'Vérifiez votre numéro' : 'تحقق من رقم هاتفك')
        : (_createAccount
            ? (fr ? 'Créer votre compte' : 'أنشئ حسابك في حرفتي')
            : (fr ? 'Bon retour !' : 'مرحباً بعودتك'));
    final subtitle = fr
        ? 'Trouvez les artisans et les services près de chez vous.'
        : 'اكتشف الحرفيين والخدمات القريبة منك، وتواصل معهم بسهولة.';

    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _AuthHero(
                  french: fr,
                  onLocaleChanged: widget.onLocaleChanged,
                ),
                Transform.translate(
                  offset: const Offset(0, -26),
                  child: Container(
                    width: double.infinity,
                    constraints: BoxConstraints(minHeight: constraints.maxHeight * .56),
                    decoration: const BoxDecoration(
                      color: _paper,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                      boxShadow: [
                        BoxShadow(color: Color(0x18000000), blurRadius: 18, offset: Offset(0, -5)),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Container(
                                  width: 42,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD8D4C9),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  color: const Color(0xFF15211D),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                _codeSent
                                    ? (fr ? 'Nous avons envoyé un code à votre téléphone.' : 'أرسلنا رمز التحقق إلى هاتفك.')
                                    : subtitle,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: const Color(0xFF59665F),
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 22),
                              if (!_codeSent) ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: _ModeChip(
                                        label: fr ? 'Connexion' : 'تسجيل الدخول',
                                        selected: !_createAccount,
                                        onTap: _busy ? null : () => setState(() {
                                          _createAccount = false;
                                          _message = null;
                                        }),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _ModeChip(
                                        label: fr ? 'Créer un compte' : 'حساب جديد',
                                        selected: _createAccount,
                                        onTap: _busy ? null : () => setState(() {
                                          _createAccount = true;
                                          _message = null;
                                        }),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                              ],
                              if (_message != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  margin: const EdgeInsets.only(bottom: 14),
                                  decoration: BoxDecoration(
                                    color: _messageIsError
                                        ? const Color(0xFFFFE8E5)
                                        : const Color(0xFFDDF1E7),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Text(
                                    _message!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _messageIsError
                                          ? const Color(0xFF9D2820)
                                          : _emeraldDeep,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                              if (!_codeSent && _createAccount) ...[
                                _AuthField(
                                  controller: _fullName,
                                  label: fr ? 'Nom complet' : 'الاسم الكامل',
                                  icon: Icons.person_outline_rounded,
                                  keyboardType: TextInputType.name,
                                  enabled: !_busy,
                                ),
                                const SizedBox(height: 13),
                              ],
                              _AuthField(
                                controller: _phone,
                                label: fr ? 'Numéro de téléphone (+213...)' : 'رقم الهاتف (+213...)',
                                icon: Icons.phone_rounded,
                                keyboardType: TextInputType.phone,
                                enabled: !_busy && !_codeSent,
                              ),
                              if (_codeSent) ...[
                                const SizedBox(height: 13),
                                _AuthField(
                                  controller: _code,
                                  label: fr ? 'Code de vérification SMS' : 'رمز التحقق المرسل عبر SMS',
                                  icon: Icons.lock_outline_rounded,
                                  keyboardType: TextInputType.number,
                                  enabled: !_busy,
                                ),
                              ],
                              const SizedBox(height: 18),
                              SizedBox(
                                height: 54,
                                child: FilledButton(
                                  onPressed: _busy ? null : (_codeSent ? _verifyCode : _sendCode),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _emerald,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                    elevation: 2,
                                  ),
                                  child: _busy
                                      ? const SizedBox(
                                          width: 21,
                                          height: 21,
                                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                        )
                                      : Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(_codeSent ? Icons.verified_rounded : Icons.arrow_forward_rounded, size: 20),
                                            const SizedBox(width: 9),
                                            Text(
                                              _codeSent
                                                  ? (fr ? 'Vérifier le code' : 'تأكيد الرمز')
                                                  : (fr ? 'Recevoir un code SMS' : 'إرسال رمز التحقق'),
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                              if (_codeSent) ...[
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: _busy ? null : () => setState(() {
                                    _codeSent = false;
                                    _code.clear();
                                    _message = null;
                                  }),
                                  child: Text(fr ? 'Modifier le numéro' : 'تغيير رقم الهاتف'),
                                ),
                              ] else ...[
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    const Expanded(child: Divider(color: Color(0xFFD8D4C9))),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      child: Text(fr ? 'OU' : 'أو', style: const TextStyle(color: Color(0xFF7A847E), fontWeight: FontWeight.w600)),
                                    ),
                                    const Expanded(child: Divider(color: Color(0xFFD8D4C9))),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  height: 52,
                                  child: OutlinedButton.icon(
                                    onPressed: _busy ? null : _googleSignIn,
                                    icon: const Icon(Icons.g_mobiledata_rounded, size: 27),
                                    label: Text(fr ? 'Continuer avec Google' : 'المتابعة باستعمال Google'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF24342C),
                                      side: const BorderSide(color: Color(0xFFC8CFCB)),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 22),
                              Text(
                                fr
                                    ? 'En continuant, vous acceptez les conditions d’utilisation et la politique de confidentialité.'
                                    : 'بالمتابعة، أنت توافق على شروط الاستخدام وسياسة الخصوصية.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFF68736D),
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (!_codeSent)
                                Text(
                                  fr
                                      ? 'Un compte est créé automatiquement si votre numéro est nouveau.'
                                      : 'إذا كان رقمك جديداً، سيتم إنشاء حسابك تلقائياً بعد تأكيد الرمز.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: const Color(0xFF68736D),
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthHero extends StatelessWidget {
  const _AuthHero({required this.french, required this.onLocaleChanged});
  final bool french;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 58),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_emeraldDeep, _emerald],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -45,
            right: -30,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: _gold.withValues(alpha: .18), width: 1.4),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: -35,
            child: Container(
              width: 115,
              height: 115,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: _gold.withValues(alpha: .16)),
              ),
            ),
          ),
          Column(
            children: [
              Align(
                alignment: AlignmentDirectional.topEnd,
                child: TextButton(
                  onPressed: () => onLocaleChanged(french ? const Locale('ar') : const Locale('fr')),
                  child: Text(
                    french ? 'العربية' : 'Français',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: .16),
                  border: Border.all(color: _gold.withValues(alpha: .55)),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 15, color: _gold),
                    const SizedBox(width: 6),
                    Text(french ? 'Artisans dans 69 wilayas' : 'حرفيون عبر 69 ولاية',
                      style: const TextStyle(color: _gold, fontSize: 12, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: .10),
                  border: Border.all(color: _gold.withValues(alpha: .75), width: 2),
                ),
                padding: const EdgeInsets.all(7),
                child: const Icon(Icons.handyman_rounded, color: _gold, size: 43),
              ),
              const SizedBox(height: 13),
              const Text(
                'حرفتي DZ',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                french ? 'Les artisans près de chez vous' : 'حرفيون موثوقون، وخدمات أقرب إليك',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: .88), fontSize: 14),
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _HeroPill(icon: Icons.verified_user_outlined, label: french ? 'Confiance' : 'ثقة'),
                  _HeroPill(icon: Icons.location_on_outlined, label: french ? '69 wilayas' : '69 ولاية'),
                  _HeroPill(icon: Icons.handshake_outlined, label: french ? 'Proximité' : 'قرب منك'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .10),
      border: Border.all(color: Colors.white.withValues(alpha: .18)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: _gold),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(13),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFD4EFE3) : const Color(0xFFFFFDF9),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: selected ? _emerald : const Color(0xFFC8CFCB), width: selected ? 1.4 : 1),
      ),
      child: Text(label, style: TextStyle(
        color: selected ? _emeraldDeep : const Color(0xFF526058),
        fontWeight: FontWeight.bold,
      )),
    ),
  );
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.label,
    required this.icon,
    required this.keyboardType,
    required this.enabled,
  });
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType keyboardType;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    keyboardType: keyboardType,
    textDirection: TextDirection.ltr,
    style: const TextStyle(color: Color(0xFF15211D)),
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _emerald),
      filled: true,
      fillColor: const Color(0xFFFFFDF9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFC8CFCB))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFC8CFCB))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _emerald, width: 1.6)),
    ),
  );
}
