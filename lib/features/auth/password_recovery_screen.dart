import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_text.dart';

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({super.key, required this.onCompleted});
  final VoidCallback onCompleted;

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _visible = false;
  String? _message;

  String _msg(String ar, String fr) => AppText.get(context, ar, fr);

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_password.text.length < 8) {
      setState(() => _message = _msg('كلمة المرور يجب أن تتكون من 8 أحرف على الأقل.', 'Le mot de passe doit contenir au moins 8 caractères.'));
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _message = _msg('كلمتا المرور غير متطابقتين.', 'Les mots de passe ne correspondent pas.'));
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _password.text),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_msg('تم تغيير كلمة المرور بنجاح. سجّل الدخول من جديد.', 'Mot de passe modifié. Veuillez vous reconnecter.'))),
      );
      await Supabase.instance.client.auth.signOut();
      widget.onCompleted();
    } on AuthException catch (error) {
      if (mounted) {
        final raw = error.message.toLowerCase();
        setState(() => _message = raw.contains('password')
            ? _msg('تعذّر قبول كلمة المرور. اختر كلمة مرور أخرى.', 'Mot de passe refusé. Choisissez-en un autre.')
            : _msg('انتهت صلاحية رابط الاستعادة أو تعذّر استخدامه. اطلب رابطاً جديداً.', 'Le lien a expiré ou ne peut pas être utilisé. Demandez-en un nouveau.'));
      }
    } catch (_) {
      if (mounted) setState(() => _message = _msg('تعذّر تغيير كلمة المرور. حاول مجدداً.', 'Impossible de modifier le mot de passe. Réessayez.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F0),
      appBar: AppBar(
        title: Text(fr ? 'Nouveau mot de passe' : 'كلمة مرور جديدة'),
        backgroundColor: const Color(0xFF0E5A41),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_reset_rounded, size: 64, color: Color(0xFF0E5A41)),
                const SizedBox(height: 18),
                Text(
                  fr ? 'Choisissez un nouveau mot de passe' : 'اختر كلمة مرور جديدة',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF15211D)),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _password,
                  obscureText: !_visible,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    labelText: fr ? 'Nouveau mot de passe' : 'كلمة المرور الجديدة',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _visible = !_visible),
                      icon: Icon(_visible ? Icons.visibility_off : Icons.visibility),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _confirm,
                  obscureText: !_visible,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    labelText: fr ? 'Confirmer le mot de passe' : 'تأكيد كلمة المرور',
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 14),
                  Text(_message!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9D2820))),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0E5A41),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(fr ? 'Enregistrer le nouveau mot de passe' : 'حفظ كلمة المرور الجديدة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
