-- Shops become records of their own, so visits to the same shop are linked.
-- The phone works out a shop's id from its name and area (see Shop.swift), so
-- two phones that add the same shop offline create the same id.
create table public.shops (
  user_id    uuid not null references auth.users (id) on delete cascade,
  id         uuid not null,
  name       text not null check (char_length(trim(name)) between 1 and 120),
  area       text not null default '' check (char_length(area) <= 120),
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);

alter table public.shops enable row level security;

create policy "Agents read their own shops"
  on public.shops for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Agents add their own shops"
  on public.shops for insert to authenticated
  with check ((select auth.uid()) = user_id);

revoke all on public.shops from anon, authenticated;
grant select on public.shops to authenticated;
grant insert (user_id, id, name, area) on public.shops to authenticated;

alter table public.visits
  add column shop_id      uuid,
  add column shop_area    text not null default '' check (char_length(shop_area) <= 120),
  add column follow_up_on date,
  add constraint follow_up_date_only_on_follow_ups
    check (follow_up_on is null or outcome = 'Follow up');

-- Link the visits that already exist, using the same rule as Shop.swift.
update public.visits set shop_id = encode(substring(sha256(convert_to(
  lower(regexp_replace(trim(normalize(shop_name, NFC)), '\s+', ' ', 'g')) || E'\n', 'UTF8'
)) from 1 for 16), 'hex')::uuid;

insert into public.shops (user_id, id, name)
  select distinct on (user_id, shop_id) user_id, shop_id, trim(shop_name)
  from public.visits order by user_id, shop_id, created_at;

alter table public.visits
  alter column shop_id set not null,
  add constraint visits_shop_fkey foreign key (user_id, shop_id) references public.shops (user_id, id);

create index visits_user_shop_idx on public.visits (user_id, shop_id, created_at desc);
-- Phones download what arrived since they last asked.
create index visits_user_received_idx on public.visits (user_id, received_at, id);

grant insert (shop_id, shop_area, follow_up_on) on public.visits to authenticated;
