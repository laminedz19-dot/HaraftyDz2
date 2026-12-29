# Supabase migration history recovery

## Current production state

The production migration history contains these versions, while the repository previously lacked their SQL files:

- `0001`
- `20261008225206`
- `20261008225226`
- `20261008225245`
- `20261008233102`
- `20261008233458`
- `20261008233636`
- `20261226183126`
- `20261226183150`
- `20261226183337`
- `20261226183404`
- `20261226183909`
- `20261226184518`
- `20261226184913`
- `20261226185041`
- `20261226185428`
- `20261226185526`

The matching SQL files in this pull request were reconstructed from the corresponding `supabase_migrations.schema_migrations.statements` records. They document migrations already applied to production and must not be re-run there.

## Seven files that still need migration-history repair

These files exist in the repository and their key effects were checked against the live database, but their versions are absent from the production migration history:

- `20261227190000` — auth signup profile trigger
- `20261229160000` — RLS auth init-plan optimization
- `20261229163000` — missing foreign-key indexes
- `20261229164500` — remaining foreign-key indexes
- `20261229170000` — authenticated role scope for private policies
- `20261229173000` — authenticated role scope for service-request admin policies
- `20261229174500` — revoke client execution on subscription trigger functions

Live checks confirmed the signup trigger exists, all 19 expected foreign-key indexes exist, all 11 expected policies include the authenticated role, and all four subscription trigger functions deny direct execution by anon/authenticated.

## Safe operator procedure

Do this only after confirming that the linked project is the intended production project and reviewing the current schema:

```bash
supabase link --project-ref dotmoiorzpowzwlyapbr
supabase migration list
supabase migration repair --status applied 20261227190000 20261229160000 20261229163000 20261229164500 20261229170000 20261229173000 20261229174500
supabase migration list
```

`migration repair --status applied` updates migration bookkeeping; it does not execute the SQL in those files. Do not run `supabase db push` until the before/after lists have been reviewed and the versions are confirmed as applied in the target database.

Never insert rows into `supabase_migrations.schema_migrations` manually, and do not use `migration repair` for the 17 restored historical files because those versions are already present in production history.
