# Implementation status

## First Flutter foundation
- [x] Flutter app entry point and Supabase initialization through compile-time defines.
- [x] Arabic/French locale foundation and Material 3 theme.
- [x] Phone OTP and Google OAuth entry points.
- [x] User-role resolution from public.user_roles.
- [x] Public artisan directory based on public.artisan_directory.
- [x] Wilaya and dependent commune filters based on the current database.
- [x] Initial artisan and admin home screens.
- [x] CI workflow for analyze, tests, and Android APK build.

## Not complete
- [ ] Native Android/iOS folders are generated in CI; they are not committed yet.
- [ ] Google OAuth provider settings, SMS provider, and native deep-link configuration.
- [ ] Artisan profile editor, service management, portfolio upload, and media compression.
- [ ] Subscription receipt upload and admin review actions.
- [ ] Admin pricing/payment settings and legal-document content.
- [ ] Activity-event Edge Function and user-facing analytics.
- [ ] Account-deletion Edge Function and session revocation.
- [ ] Full RLS integration tests and device testing.
- [ ] A reviewed Supabase migration capturing the already-applied hosted schema changes.

The current branch is a foundation only. Do not describe it as production-ready.
