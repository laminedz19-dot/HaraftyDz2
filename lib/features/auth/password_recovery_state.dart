import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps password recovery active through non-terminal auth events such as
/// [AuthChangeEvent.userUpdated] and [AuthChangeEvent.tokenRefreshed].
bool nextPasswordRecoveryState({
  required bool current,
  required AuthChangeEvent event,
}) {
  if (event == AuthChangeEvent.passwordRecovery) return true;
  if (event == AuthChangeEvent.signedOut) return false;
  return current;
}
