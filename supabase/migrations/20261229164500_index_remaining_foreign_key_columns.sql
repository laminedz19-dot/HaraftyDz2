-- Cover the remaining foreign-key columns that are not leading columns
-- in their existing composite primary-key indexes.
CREATE INDEX IF NOT EXISTS conversation_members_user_id_fk_idx
  ON public.conversation_members (user_id);

CREATE INDEX IF NOT EXISTS favorites_artisan_id_fk_idx
  ON public.favorites (artisan_id);

CREATE INDEX IF NOT EXISTS service_areas_commune_id_fk_idx
  ON public.service_areas (commune_id);
