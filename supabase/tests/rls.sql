-- Run by supabase/test.sh against a throwaway Postgres.
\set ON_ERROR_STOP on
\set QUIET on

-- The parts of Supabase the migration relies on.
create role anon nologin;
create role authenticated nologin;
create schema auth;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create schema storage;
create table storage.buckets (id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
create table storage.objects (bucket_id text references storage.buckets, name text, primary key (bucket_id, name));
alter table storage.objects enable row level security;
create function storage.foldername(name text) returns text[] language sql immutable as
  $$ select (string_to_array(name, '/'))[1 : array_length(string_to_array(name, '/'), 1) - 1] $$;
grant usage on schema storage to anon, authenticated;
grant all on storage.objects to anon, authenticated;
grant usage on schema auth, public to anon, authenticated;
alter default privileges in schema public grant all on tables to anon, authenticated;

\ir ../migrations/20261217000000_create_visits.sql

insert into auth.users values
  ('aaaaaaaa-0000-0000-0000-000000000000'), ('bbbbbbbb-0000-0000-0000-000000000000'),
  ('cccccccc-0000-0000-0000-000000000000');

-- Visits from before shops existed, to check that the next migration links them.
insert into visits (user_id, id, shop_name, outcome, created_at) values
  ('cccccccc-0000-0000-0000-000000000000', gen_random_uuid(), 'Corner Shop', 'No order', now()),
  ('cccccccc-0000-0000-0000-000000000000', gen_random_uuid(), ' corner  shop', 'No order', now());

\ir ../migrations/20261217120000_add_shops_and_follow_ups.sql
\ir ../migrations/20261217180000_add_orders_photos_and_targets.sql
\ir ../migrations/20261217210000_add_balance_corrections.sql
insert into targets values ('aaaaaaaa-0000-0000-0000-000000000000', '2026-12-01', 100, 5000000),
  ('bbbbbbbb-0000-0000-0000-000000000000', '2026-12-01', 50, 100);

create function public.expect_error(name text, code text, statement text) returns void language plpgsql as $$
begin
  execute statement;
  raise exception 'FAILED: % (it was allowed)', name;
exception when others then
  if sqlstate <> code then raise exception 'FAILED: % (got % %)', name, sqlstate, sqlerrm; end if;
  raise notice 'ok: %', name;
end $$;
create function public.expect(name text, passed boolean) returns void language plpgsql as $$
begin
  if passed is not true then raise exception 'FAILED: %', name; end if;
  raise notice 'ok: %', name;
end $$;

\o /dev/null
-- The same id is checked in ShopTests.swift. If one side changes, a test fails.
select expect('old visits are linked to one shop with the id the app uses',
  (select count(*) = 1 and min(id::text) = '32d6ccd7-b0b6-692e-9b92-96d5ce7ef26e' from shops));

set role authenticated;
set request.jwt.claim.sub = 'aaaaaaaa-0000-0000-0000-000000000000';

-- The two statements the app sends for each visit, run twice to mimic a retry.
do $$ begin
  for i in 1..2 loop
    insert into shops (user_id, id, name, area)
      values (auth.uid(), '99999999-0000-0000-0000-000000000000', 'A shop', 'MG Road')
      on conflict (user_id, id) do nothing;
    insert into visits (user_id, id, shop_id, shop_name, shop_area, outcome, note, created_at, follow_up_on)
      values (auth.uid(), '11111111-0000-0000-0000-000000000000', '99999999-0000-0000-0000-000000000000',
              'A shop', 'MG Road', 'Follow up', '', now(), current_date + 1)
      on conflict (user_id, id) do nothing;
  end loop;
end $$;
select expect('sending a visit twice keeps one row', (select count(*) = 1 from visits));
select expect('and keeps one shop', (select count(*) = 1 from shops));

select expect_error('cannot add a shop as someone else', '42501',
  $$insert into shops (user_id, id, name) values ('bbbbbbbb-0000-0000-0000-000000000000', gen_random_uuid(), 'x')$$);
select expect_error('cannot change a shop', '42501', $$update shops set name = 'x'$$);
select expect_error('a visit needs a shop that exists', '23503',
  $$insert into visits (user_id, id, shop_id, shop_name, outcome, created_at) values (auth.uid(), gen_random_uuid(), gen_random_uuid(), 'x', 'No order', now())$$);
select expect_error('only follow-ups can have a follow-up date', '23514',
  $$insert into visits (user_id, id, shop_id, shop_name, outcome, created_at, follow_up_on) values (auth.uid(), gen_random_uuid(), '99999999-0000-0000-0000-000000000000', 'x', 'No order', now(), current_date)$$);
select expect_error('cannot add a visit as someone else', '42501',
  $$insert into visits (user_id, id, shop_name, outcome, created_at) values ('bbbbbbbb-0000-0000-0000-000000000000', gen_random_uuid(), 'x', 'No order', now())$$);
select expect_error('cannot change a visit', '42501', $$update visits set note = 'x'$$);
select expect_error('cannot delete a visit', '42501', $$delete from visits$$);
select expect_error('cannot set received_at', '42501',
  $$insert into visits (user_id, id, shop_id, shop_name, outcome, created_at, received_at) values (auth.uid(), gen_random_uuid(), '99999999-0000-0000-0000-000000000000', 'x', 'No order', now(), now())$$);
select expect_error('blank shop name is refused', '23514',
  $$insert into visits (user_id, id, shop_id, shop_name, outcome, created_at) values (auth.uid(), gen_random_uuid(), '99999999-0000-0000-0000-000000000000', '  ', 'No order', now())$$);
select expect_error('unknown outcome is refused', '23514',
  $$insert into visits (user_id, id, shop_id, shop_name, outcome, created_at) values (auth.uid(), gen_random_uuid(), '99999999-0000-0000-0000-000000000000', 'x', 'Maybe', now())$$);


insert into visits (user_id, id, shop_id, shop_name, outcome, created_at, items, collected_paise, stock_note, competitor_note, contact_name, contact_phone)
  values (auth.uid(), '22222222-0000-0000-0000-000000000000', '99999999-0000-0000-0000-000000000000', 'A shop', 'Order placed', now(),
          '[{"name":"Tea","quantity":2,"price_paise":12000}]', 5000, 'Low on tea', '', 'Asha', '9876543210');
select expect('an order is stored with its items', (select items->0->>'price_paise' = '12000' from visits where collected_paise = 5000));
insert into visits (user_id, id, shop_id, shop_name, outcome, created_at, adjustment_paise)
  values (auth.uid(), gen_random_uuid(), '99999999-0000-0000-0000-000000000000', 'A shop', 'No order', now(), -500);
select expect('a correction can go either way', (select sum(adjustment_paise) = -500 from visits));
select expect_error('only orders can have items', '23514',
  $$insert into visits (user_id, id, shop_id, shop_name, outcome, created_at, items) values (auth.uid(), gen_random_uuid(), '99999999-0000-0000-0000-000000000000', 'x', 'No order', now(), '[{}]')$$);
select expect_error('a payment cannot be negative', '23514',
  $$insert into visits (user_id, id, shop_id, shop_name, outcome, created_at, collected_paise) values (auth.uid(), gen_random_uuid(), '99999999-0000-0000-0000-000000000000', 'x', 'No order', now(), -1)$$);
select expect('an agent sees only their own target', (select count(*) = 1 and min(visits) = 100 from targets));
select expect_error('an agent cannot change a target', '42501', $$update targets set visits = 1$$);
select expect_error('an agent cannot add a target', '42501', $$insert into targets values (auth.uid(), '2027-01-01', 1, 1)$$);
insert into storage.objects values ('visit-photos', auth.uid() || '/v/shelf-1.jpg');
select expect('an agent sees their own photo', (select count(*) = 1 from storage.objects));
select expect_error('cannot add a photo to another folder', '42501',
  $$insert into storage.objects values ('visit-photos', 'bbbbbbbb-0000-0000-0000-000000000000/v/shelf-1.jpg')$$);

set request.jwt.claim.sub = 'bbbbbbbb-0000-0000-0000-000000000000';
select expect('another agent cannot see the photo', (select count(*) = 0 from storage.objects));
select expect('another agent sees none of them', (select count(*) = 0 from visits) and (select count(*) = 0 from shops));
insert into shops (user_id, id, name) values (auth.uid(), '99999999-0000-0000-0000-000000000000', 'B shop');
insert into visits (user_id, id, shop_id, shop_name, outcome, note, created_at)
  values (auth.uid(), '11111111-0000-0000-0000-000000000000', '99999999-0000-0000-0000-000000000000', 'B shop', 'No order', '', now())
  on conflict (user_id, id) do nothing;
select expect('the same id from another agent is kept separately', (select count(*) = 1 and min(shop_name) = 'B shop' from visits));

set role anon;
set request.jwt.claim.sub = '';
select expect_error('signed-out users cannot read', '42501', 'select * from visits');
select expect_error('signed-out users cannot add', '42501',
  $$insert into visits (user_id, id, shop_name, outcome, created_at) values ('aaaaaaaa-0000-0000-0000-000000000000', gen_random_uuid(), 'x', 'No order', now())$$);

reset role;
delete from auth.users where id = 'aaaaaaaa-0000-0000-0000-000000000000';
select expect('deleting a user removes their shops and visits',
  not exists (select from shops where user_id::text like 'aaaa%') and not exists (select from visits where user_id::text like 'aaaa%'));
