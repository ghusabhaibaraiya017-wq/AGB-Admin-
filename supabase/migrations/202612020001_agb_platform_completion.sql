-- AGB admin/public platform completion migration (additive; preserves existing content)
begin;

-- Complete the requested 20 core categories. Legacy "photo" and "about" entries are retained.
update public.categories set name = v.name, icon = v.icon, sort_order = v.sort_order, is_active = true, updated_at = now()
from (values
  ('youth','યુવાનો','👥',1),
  ('students','વિદ્યાર્થીઓ','🎓',2),
  ('farmers','ખેડૂતો','🌾',3),
  ('jobs','સરકારી નોકરી','💼',4),
  ('disability-support','દિવ્યાંગ સહાય','♿',5),
  ('schemes','સરકારી યોજનાઓ','🏛️',6),
  ('education','શિક્ષણ','📚',7),
  ('agriculture','ખેતી','🚜',8),
  ('news','સમાચાર','📰',9),
  ('announcements','મહત્વપૂર્ણ જાહેરાત','📢',10),
  ('course','Course','📘',11),
  ('army-motivation','Special Army Motivation','🪖',12),
  ('army-training','Army Training Information','🏃',13),
  ('army-force','Army Force About','🇮🇳',14),
  ('police','Police About','👮',15),
  ('private-job','Private Job','🏢',16),
  ('forest','Forest','🌳',17),
  ('gk','GK','🧠',18),
  ('reselling','Reselling','🛍️',19),
  ('feed','Feed','🎬',20)
) as v(slug,name,icon,sort_order)
where public.categories.slug = v.slug;

insert into public.categories (slug,name,icon,sort_order,is_active)
values
 ('gk','GK','🧠',18,true),
 ('reselling','Reselling','🛍️',19,true),
 ('feed','Feed','🎬',20,true)
on conflict (slug) do update set name=excluded.name, icon=excluded.icon, sort_order=excluded.sort_order, is_active=true, updated_at=now();

-- Scheduling metadata and dashboard counters.
alter table public.feed_posts add column if not exists scheduled_at timestamptz;
alter table public.gk_questions add column if not exists scheduled_at timestamptz;
alter table public.posts add column if not exists view_count bigint not null default 0;
create index if not exists posts_category_status_schedule_idx on public.posts(category_id,status,published_at);
create index if not exists section_content_key_status_schedule_idx on public.section_content(section_key,status,scheduled_at);
create index if not exists feed_posts_publish_schedule_idx on public.feed_posts(is_published,scheduled_at);
create index if not exists gk_questions_active_schedule_idx on public.gk_questions(is_active,scheduled_at);

-- A separate activity log requested by the admin console specification.
create table if not exists public.activity_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.activity_logs enable row level security;
drop policy if exists "Admins read activity logs" on public.activity_logs;
create policy "Admins read activity logs" on public.activity_logs for select to authenticated
using (exists (select 1 from public.admin_roles ar where ar.user_id=(select auth.uid()) and ar.is_active and ar.role in ('super_admin','admin')));
drop policy if exists "Admins insert activity logs" on public.activity_logs;
create policy "Admins insert activity logs" on public.activity_logs for insert to authenticated
with check (actor_id=(select auth.uid()) and exists (select 1 from public.admin_roles ar where ar.user_id=(select auth.uid()) and ar.is_active and ar.role in ('super_admin','admin','editor')));

-- Dedicated public media buckets; keep the existing agb-media bucket intact for backwards compatibility.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values
 ('category-images','category-images',true,10485760,array['image/jpeg','image/png','image/webp','image/avif']),
 ('post-images','post-images',true,10485760,array['image/jpeg','image/png','image/webp','image/avif']),
 ('feed-media','feed-media',true,104857600,array['image/jpeg','image/png','image/webp','image/avif','video/mp4','video/webm','video/quicktime'])
on conflict (id) do update set public=true, file_size_limit=excluded.file_size_limit, allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists "AGB admins upload media" on storage.objects;
create policy "AGB admins upload media" on storage.objects for insert to authenticated
with check (bucket_id in ('category-images','post-images','feed-media') and exists (
 select 1 from public.admin_roles ar where ar.user_id=(select auth.uid()) and ar.is_active and ar.role in ('super_admin','admin','editor')
));
drop policy if exists "AGB admins update media" on storage.objects;
create policy "AGB admins update media" on storage.objects for update to authenticated
using (bucket_id in ('category-images','post-images','feed-media') and exists (
 select 1 from public.admin_roles ar where ar.user_id=(select auth.uid()) and ar.is_active and ar.role in ('super_admin','admin','editor')
))
with check (bucket_id in ('category-images','post-images','feed-media') and exists (
 select 1 from public.admin_roles ar where ar.user_id=(select auth.uid()) and ar.is_active and ar.role in ('super_admin','admin','editor')
));
drop policy if exists "AGB admins delete media" on storage.objects;
create policy "AGB admins delete media" on storage.objects for delete to authenticated
using (bucket_id in ('category-images','post-images','feed-media') and exists (
 select 1 from public.admin_roles ar where ar.user_id=(select auth.uid()) and ar.is_active and ar.role in ('super_admin','admin','editor')
));

-- Scheduled section content is not visible before its scheduled timestamp.
drop policy if exists "section_content_public_read" on public.section_content;
create policy "section_content_public_read" on public.section_content for select to anon, authenticated
using (status='published' and (scheduled_at is null or scheduled_at<=now()));

-- Feed and GK scheduled rows become public only once their timestamp is reached.
drop policy if exists "Public can read published feed posts" on public.feed_posts;
create policy "Public can read published feed posts" on public.feed_posts for select to anon, authenticated
using (is_published=true and (scheduled_at is null or scheduled_at<=now()));
drop policy if exists "Public can read active GK questions" on public.gk_questions;
create policy "Public can read active GK questions" on public.gk_questions for select to anon, authenticated
using (is_active=true and (scheduled_at is null or scheduled_at<=now()));

grant select on public.activity_logs to authenticated;
grant insert on public.activity_logs to authenticated;
grant usage, select on sequence public.activity_logs_id_seq to authenticated;

commit;
