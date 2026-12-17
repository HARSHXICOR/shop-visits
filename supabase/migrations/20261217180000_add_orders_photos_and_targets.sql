-- Orders, payments, notes and contacts belong to the visit that recorded them,
-- so a visit still never changes. The app adds them up.
alter table public.visits
  add column items           jsonb not null default '[]'
    check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) <= 50),
  add column collected_paise bigint not null default 0 check (collected_paise >= 0),
  add column stock_note      text not null default '' check (char_length(stock_note) <= 500),
  add column competitor_note text not null default '' check (char_length(competitor_note) <= 500),
  add column contact_name    text check (char_length(contact_name) <= 120),
  add column contact_phone   text check (char_length(contact_phone) <= 40),
  add constraint items_only_on_orders check (items = '[]' or outcome = 'Order placed');

grant insert (items, collected_paise, stock_note, competitor_note, contact_name, contact_phone)
  on public.visits to authenticated;

-- One row per person per month. Set by the company in the Supabase dashboard;
-- the app can only read it.
create table public.targets (
  user_id     uuid not null references auth.users (id) on delete cascade,
  month       date not null check (extract(day from month) = 1),
  visits      integer not null default 0 check (visits >= 0),
  sales_paise bigint not null default 0 check (sales_paise >= 0),
  primary key (user_id, month)
);

alter table public.targets enable row level security;

create policy "Agents read their own targets"
  on public.targets for select to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.targets from anon, authenticated;
grant select on public.targets to authenticated;

-- Photos are stored as <user id>/<visit id>/<kind>-<photo id>.jpg in a private
-- bucket. With no update or delete policy, a photo can't be replaced or removed.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('visit-photos', 'visit-photos', false, 5242880, array['image/jpeg']);

create policy "Agents add photos to their own folder"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'visit-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Agents see photos in their own folder"
  on storage.objects for select to authenticated
  using (bucket_id = 'visit-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
