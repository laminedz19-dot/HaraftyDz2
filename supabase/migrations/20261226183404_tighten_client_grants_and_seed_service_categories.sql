-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

-- Tighten client grants to the exact operations used by the app.
revoke all on table public.profiles from anon, authenticated;
grant select on table public.profiles to authenticated;
grant insert (id, display_name, phone, locale) on table public.profiles to authenticated;
grant update (display_name, phone, locale) on table public.profiles to authenticated;

revoke all on table public.artisan_profiles from anon, authenticated;
grant select on table public.artisan_profiles to anon, authenticated;
grant insert (user_id, category_id, bio) on table public.artisan_profiles to authenticated;
grant update (category_id, bio, is_available) on table public.artisan_profiles to authenticated;

revoke all on table public.service_requests from anon, authenticated;
grant select on table public.service_requests to authenticated;
grant insert (customer_id, artisan_id, commune_id, description) on table public.service_requests to authenticated;
grant update (status, proposed_at) on table public.service_requests to authenticated;

revoke all on table public.user_roles from anon, authenticated;
grant select on table public.user_roles to authenticated;

revoke all on table public.artisan_services from anon, authenticated;
grant select on table public.artisan_services to anon, authenticated;
grant insert (artisan_id, title, description, price_min, price_max) on table public.artisan_services to authenticated;
grant update (title, description, price_min, price_max, is_active) on table public.artisan_services to authenticated;
grant delete on table public.artisan_services to authenticated;

revoke all on table public.wilayas, public.communes, public.categories from anon, authenticated;
grant select on table public.wilayas, public.communes, public.categories to anon, authenticated;

create unique index if not exists categories_name_ar_unique_idx
  on public.categories (lower(name_ar));

insert into public.categories (name_ar, name_fr) values
  ('البناء والأشغال', 'Construction et travaux'),
  ('السباكة', 'Plomberie'),
  ('الكهرباء', 'Électricité'),
  ('النجارة', 'Menuiserie'),
  ('الطلاء والديكور', 'Peinture et décoration'),
  ('التبليط', 'Carrelage'),
  ('التدفئة والتكييف', 'Chauffage et climatisation'),
  ('الحدادة واللحام', 'Ferronnerie et soudure'),
  ('الألمنيوم والزجاج', 'Aluminium et vitrerie'),
  ('الأقفال', 'Serrurerie'),
  ('إصلاح الأجهزة الكهرومنزلية', 'Réparation électroménager'),
  ('ميكانيك السيارات', 'Mécanique automobile'),
  ('التنظيف', 'Nettoyage'),
  ('البستنة', 'Jardinage'),
  ('الخياطة', 'Couture'),
  ('الحلاقة والتجميل', 'Coiffure et esthétique'),
  ('الإعلام الآلي', 'Informatique'),
  ('النقل والترحيل', 'Transport et déménagement'),
  ('التصوير', 'Photographie'),
  ('خدمات أخرى', 'Autres services')
on conflict do nothing;
;\n