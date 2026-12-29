abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured => isValid(
        url: supabaseUrl,
        publishableKey: supabasePublishableKey,
      );

  /// Validates build-time Supabase settings before initialization.
  ///
  /// A malformed HTTPS prefix (for example, "https://") must not be treated
  /// as a configured endpoint because Supabase initialization would then fail
  /// before the application can display its setup guidance.
  static bool isValid({
    required String url,
    required String publishableKey,
  }) {
    final normalizedUrl = url.trim();
    final normalizedKey = publishableKey.trim();
    final uri = Uri.tryParse(normalizedUrl);

    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        uri.hasQuery == false &&
        uri.hasFragment == false &&
        normalizedKey.isNotEmpty;
  }
}
