-- Allow artisans to create/update only the editable fields used by the
-- artisan profile form. Keep verification, coordinates, media paths and
-- subscription/trial fields server-managed.
revoke insert, update on table public.artisan_profiles from anon, authenticated;

grant insert (
  user_id,
  category_id,
  bio,
  experience_years,
  wilaya_id,
  commune_id,
  is_available
) on table public.artisan_profiles to authenticated;

grant update (
  category_id,
  bio,
  experience_years,
  wilaya_id,
  commune_id,
  is_available
) on table public.artisan_profiles to authenticated;
