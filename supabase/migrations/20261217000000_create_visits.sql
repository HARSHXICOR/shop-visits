-- One row per shop visit. The phone creates the id, so sending a visit again
-- after a lost reply finds the same row instead of adding a second one.
create table public.visits (
  user_id     uuid not null references auth.users (id) on delete cascade,
  id          uuid not null,
  shop_name   text not null check (char_length(trim(shop_name)) between 1 and 120),
  outcome     text not null check (outcome in ('Order placed', 'No order', 'Follow up', 'Shop closed')),
  note        text not null default '' check (char_length(note) <= 2000),
  created_at  timestamptz not null,
  received_at timestamptz not null default now(),
  -- Includes user_id so one user's id can never collide with another's.
  primary key (user_id, id)
);

create index visits_user_created_idx on public.visits (user_id, created_at desc);

alter table public.visits enable row level security;

create policy "Agents read their own visits"
  on public.visits for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Agents add their own visits"
  on public.visits for insert to authenticated
  with check ((select auth.uid()) = user_id);

-- Second layer: the app can only read and insert. There is no way to change or
-- delete a visit, and received_at is always set by the server.
revoke all on public.visits from anon, authenticated;
grant select on public.visits to authenticated;
grant insert (user_id, id, shop_name, outcome, note, created_at) on public.visits to authenticated;
