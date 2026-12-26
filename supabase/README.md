# Supabase schema and migrations

The hosted project dotmoiorzpowzwlyapbr has received database changes directly through the Supabase SQL interface.

Those hosted changes have not yet been captured as a complete, reviewed migration history in this repository. Do not create a guessed baseline migration from partial schema summaries.

Before production:
1. Link the Supabase CLI to the intended project using a developer-controlled access token.
2. Pull the live schema into a new migration using the current Supabase CLI workflow.
3. Review generated SQL, especially RLS policies, triggers, storage policies, views, and scheduled jobs.
4. Test applying the migration to a clean local database.
5. Verify the resulting schema and run Supabase security/performance advisors.

Never commit access tokens, service-role keys, database passwords, or receipt files.
