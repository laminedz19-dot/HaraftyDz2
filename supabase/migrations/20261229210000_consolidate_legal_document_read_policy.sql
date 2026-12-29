-- Preserve published-document visibility and administrator access in one SELECT policy.
drop policy if exists "admin legal documents read all" on public.legal_documents;
drop policy if exists "published legal documents public read" on public.legal_documents;

create policy "published or admin reads legal documents"
on public.legal_documents
for select
to public
using (
  is_published = true
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
);
