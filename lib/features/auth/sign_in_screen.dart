import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';

const _emeraldDeep = Color(0xFF06291D);
const _emerald = Color(0xFF0E5A41);
const _gold = Color(0xFFE7B64C);
const _paper = Color(0xFFF8F6F0);

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.onLocaleChanged, required this.onBrowseGuest});
  final ValueChanged<Locale> onLocaleChanged;
  final VoidCallback onBrowseGuest;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _createAccount = false;
  bool _passwordVisible = false;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  String _safeAuthMessage(Object error) {
    final raw = error.toString().toLowerCase();
    if (raw.contains('socketexception') || raw.contains('failed host lookup') || raw.contains('network')) {
      return _msg('تعذّر الاتصال. تحقق من الإنترنت وحاول مجدداً.', 'Connexion impossible. Vérifiez Internet et réessayez.');
    }
    if (raw.contains('invalid login credentials')) {
      return _msg('البريد الإلكتروني أو كلمة المرور غير صحيحة.', 'E-mail ou mot de passe incorrect.');
    }
    if (raw.contains('already registered') || raw.contains('user already registered')) {
      return _msg('هذا البريد مسجّل من قبل. جرّب تسجيل الدخول.', 'Cette adresse est déjà inscrite. Essayez de vous connecter.');
    }
    if (raw.contains('password should be') || raw.contains('weak_password')) {
      return _msg('كلمة المرور ضعيفة. اختر كلمة مرور أقوى.', 'Mot de passe trop faible. Choisissez-en un plus robuste.');
    }
    if (raw.contains('email not confirmed')) {
      return _msg('يرجى تأكيد بريدك الإلكتروني أولاً.', 'Veuillez d’abord confirmer votre adresse e-mail.');
    }
    if (raw.contains('invalid api key') || raw.contains('invalid_api_key') || raw.contains('unauthorized')) {
      return _msg('تعذّر الاتصال بخدمة الحسابات بسبب إعدادات التطبيق. حدّث التطبيق إلى آخر نسخة أو تواصل مع الدعم.', 'Connexion au service des comptes impossible à cause de la configuration. Mettez l’application à jour ou contactez l’assistance.');
    }
    return _msg('تعذّر إتمام العملية. حاول مجدداً بعد قليل.', 'Opération impossible. Réessayez dans quelques instants.');
  }

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _msg(String ar, String fr) => AppText.get(context, ar, fr);

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    final name = _name.text.trim();

    if (!email.contains('@') || !email.contains('.')) {
      setState(() {
        _message = _msg('أدخل بريداً إلكترونياً صحيحاً.', 'Saisissez une adresse e-mail valide.');
        _messageIsError = true;
      });
      return;
    }
    if (password.length < 8) {
      setState(() {
        _message = _msg('كلمة المرور يجب أن تتكون من 8 أحرف على الأقل.', 'Le mot de passe doit contenir au moins 8 caractères.');
        _messageIsError = true;
      });
      return;
    }
    if (_createAccount && name.length < 3) {
      setState(() {
        _message = _msg('أدخل اسمك الكامل.', 'Saisissez votre nom complet.');
        _messageIsError = true;
      });
      return;
    }

    setState(() { _busy = true; _message = null; });
    try {
      if (_createAccount) {
        final response = await _client.auth.signUp(
          email: email,
          password: password,
          data: {'full_name': name},
        );
        if (mounted) {
          setState(() {
            _message = response.session == null
                ? _msg('تم إنشاء الحساب. تحقق من بريدك الإلكتروني لتفعيل الحساب، ثم سجّل الدخول.', 'Compte créé. Vérifiez votre e-mail pour confirmer le compte, puis connectez-vous.')
                : _msg('تم إنشاء حسابك بنجاح.', 'Votre compte a été créé avec succès.');
            _messageIsError = false;
            _createAccount = false;
            _password.clear();
          });
        }
      } else {
        await _client.auth.signInWithPassword(email: email, password: password);
      }
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _message = _safeAuthMessage(error);
          _messageIsError = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = _msg('تعذر إتمام العملية. تحقق من اتصال الإنترنت وحاول مجدداً.', 'Impossible de terminer. Vérifiez votre connexion et réessayez.');
          _messageIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _message = _msg('أدخل بريدك الإلكتروني أولاً لإرسال رابط استعادة كلمة المرور.', 'Saisissez d’abord votre e-mail pour recevoir le lien de réinitialisation.');
        _messageIsError = true;
      });
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await _client.auth.resetPasswordForEmail(email, redirectTo: 'dz.harafty.haraftydz2://reset-password');
      if (mounted) {
        setState(() {
          _message = _msg('إذا كان البريد مسجلاً، ستصلك رسالة لاستعادة كلمة المرور.', 'Si cette adresse est enregistrée, vous recevrez un e-mail de réinitialisation.');
          _messageIsError = false;
        });
      }
    } on AuthException catch (error) {
      if (mounted) setState(() { _message = _safeAuthMessage(error); _messageIsError = true; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: Column(
              children: [
                _AuthHero(french: fr, onLocaleChanged: widget.onLocaleChanged),
                Transform.translate(
                  offset: const Offset(0, -26),
                  child: Container(
                    width: double.infinity,
                    constraints: BoxConstraints(minHeight: constraints.maxHeight * .58),
                    decoration: const BoxDecoration(
                      color: _paper,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                      boxShadow: [BoxShadow(color: Color(0x18000000), blurRadius: 18, offset: Offset(0, -5))],
                    ),
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: const Color(0xFFD8D4C9), borderRadius: BorderRadius.circular(20)))),
                            const SizedBox(height: 20),
                            Text(
                              _createAccount ? (fr ? 'Créer votre compte' : 'إنشاء حساب جديد') : (fr ? 'Bon retour !' : 'مرحباً بعودتك'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: const Color(0xFF15211D), fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              fr ? 'Connectez-vous pour trouver les artisans près de chez vous.' : 'سجّل الدخول لاكتشاف الحرفيين والخدمات القريبة منك.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF59665F), height: 1.5),
                            ),
                            const SizedBox(height: 22),
                            Row(children: [
                              Expanded(child: _ModeChip(label: fr ? 'Connexion' : 'تسجيل الدخول', selected: !_createAccount, onTap: _busy ? null : () => setState(() { _createAccount = false; _message = null; }))),
                              const SizedBox(width: 10),
                              Expanded(child: _ModeChip(label: fr ? 'Créer un compte' : 'حساب جديد', selected: _createAccount, onTap: _busy ? null : () => setState(() { _createAccount = true; _message = null; }))),
                            ]),
                            const SizedBox(height: 18),
                            if (_message != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 14),
                                decoration: BoxDecoration(
                                  color: _messageIsError ? const Color(0xFFFFE8E5) : const Color(0xFFDDF1E7),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Text(_message!, textAlign: TextAlign.center, style: TextStyle(color: _messageIsError ? const Color(0xFF9D2820) : _emeraldDeep, height: 1.4)),
                              ),
                            ],
                            if (_createAccount) ...[
                              _AuthField(controller: _name, label: fr ? 'Nom complet' : 'الاسم الكامل', icon: Icons.person_outline_rounded, keyboardType: TextInputType.name, enabled: !_busy),
                              const SizedBox(height: 13),
                            ],
                            _AuthField(controller: _email, label: fr ? 'Adresse e-mail' : 'البريد الإلكتروني', icon: Icons.email_outlined, keyboardType: TextInputType.emailAddress, enabled: !_busy),
                            const SizedBox(height: 13),
                            _AuthField(
                              controller: _password,
                              label: fr ? 'Mot de passe' : 'كلمة المرور',
                              icon: Icons.lock_outline_rounded,
                              keyboardType: TextInputType.visiblePassword,
                              enabled: !_busy,
                              obscureText: !_passwordVisible,
                              suffix: IconButton(
                                onPressed: () => setState(() => _passwordVisible = !_passwordVisible),
                                icon: Icon(_passwordVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: _emerald),
                              ),
                            ),
                            if (!_createAccount)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton(onPressed: _busy ? null : _resetPassword, child: Text(fr ? 'Mot de passe oublié ?' : 'نسيت كلمة المرور؟', style: const TextStyle(color: _emerald))),
                              )
                            else
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(fr ? '8 caractères minimum.' : 'ثمانية أحرف على الأقل لكلمة المرور.', style: const TextStyle(color: Color(0xFF68736D), fontSize: 12)),
                              ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 54,
                              child: FilledButton(
                                onPressed: _busy ? null : _submit,
                                style: FilledButton.styleFrom(backgroundColor: _emerald, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), elevation: 2),
                                child: _busy
                                    ? const SizedBox(width: 21, height: 21, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                        Icon(_createAccount ? Icons.person_add_alt_1_rounded : Icons.login_rounded, size: 20),
                                        const SizedBox(width: 9),
                                        Text(_createAccount ? (fr ? 'Créer mon compte' : 'إنشاء الحساب') : (fr ? 'Se connecter' : 'تسجيل الدخول'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                      ]),
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : widget.onBrowseGuest,
                              icon: const Icon(Icons.campaign_outlined),
                              label: Text(fr ? 'Parcourir les annonces sans compte' : 'تصفح الإعلانات دون تسجيل'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _emerald,
                                side: const BorderSide(color: _emerald),
                                padding: const EdgeInsets.symmetric(vertical: 13),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              fr ? 'Un accès simple et sécurisé à votre espace Harafty.' : 'يمكنك التصفح دون حساب، ويلزم تسجيل الدخول لإرسال طلب خدمة.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF68736D), height: 1.5),
                            ),
                          ],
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
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 58),
    decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_emeraldDeep, _emerald])),
    child: Stack(children: [
      Positioned(top: -45, right: -30, child: Container(width: 170, height: 170, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _gold.withValues(alpha: .18), width: 1.4)))),
      Positioned(bottom: 0, left: -35, child: Container(width: 115, height: 115, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _gold.withValues(alpha: .16))))),
      Column(children: [
        Align(alignment: AlignmentDirectional.topEnd, child: TextButton(onPressed: () => onLocaleChanged(french ? const Locale('ar') : const Locale('fr')), child: Text(french ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(color: _gold.withValues(alpha: .16), border: Border.all(color: _gold.withValues(alpha: .55)), borderRadius: BorderRadius.circular(30)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.auto_awesome_rounded, size: 15, color: _gold),
            const SizedBox(width: 6),
            Text(french ? 'Artisans dans 69 wilayas' : 'حرفيون عبر 69 ولاية', style: const TextStyle(color: _gold, fontSize: 12, fontWeight: FontWeight.bold)),
          ]),
        ),
        const SizedBox(height: 20),
        Container(width: 82, height: 82, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .10), border: Border.all(color: _gold.withValues(alpha: .75), width: 2)), padding: const EdgeInsets.all(7), child: const Icon(Icons.handyman_rounded, color: _gold, size: 43)),
        const SizedBox(height: 13),
        const Text('حرفتي DZ', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(french ? 'Les artisans près de chez vous' : 'حرفيون موثوقون، وخدمات أقرب إليك', textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: .88), fontSize: 14)),
        const SizedBox(height: 20),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          _HeroPill(icon: Icons.verified_user_outlined, label: french ? 'Confiance' : 'ثقة'),
          _HeroPill(icon: Icons.location_on_outlined, label: french ? '69 wilayas' : '69 ولاية'),
          _HeroPill(icon: Icons.handshake_outlined, label: french ? 'Proximité' : 'قرب منك'),
        ]),
      ]),
    ]),
  );
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .10), border: Border.all(color: Colors.white.withValues(alpha: .18)), borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 15, color: _gold),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
    ]),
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
      decoration: BoxDecoration(color: selected ? const Color(0xFFD4EFE3) : const Color(0xFFFFFDF9), borderRadius: BorderRadius.circular(13), border: Border.all(color: selected ? _emerald : const Color(0xFFC8CFCB), width: selected ? 1.4 : 1)),
      child: Text(label, style: TextStyle(color: selected ? _emeraldDeep : const Color(0xFF526058), fontWeight: FontWeight.bold)),
    ),
  );
}

class _AuthField extends StatelessWidget {
  const _AuthField({required this.controller, required this.label, required this.icon, required this.keyboardType, required this.enabled, this.obscureText = false, this.suffix});
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType keyboardType;
  final bool enabled;
  final bool obscureText;
  final Widget? suffix;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    keyboardType: keyboardType,
    obscureText: obscureText,
    textDirection: TextDirection.ltr,
    style: const TextStyle(color: Color(0xFF15211D)),
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _emerald),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFFFFDF9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFC8CFCB))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFC8CFCB))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _emerald, width: 1.6)),
    ),
  );
}
