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
grant usage on schema auth, public to anon, authenticated;
alter default privileges in schema public grant all on tables to anon, authenticated;

\ir ../migrations/20261217000000_create_visits.sql

insert into auth.users values
  ('aaaaaaaa-0000-0000-0000-000000000000'), ('bbbbbbbb-0000-0000-0000-000000000000');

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
set role authenticated;
set request.jwt.claim.sub = 'aaaaaaaa-0000-0000-0000-000000000000';

-- The statement the app's upsert becomes, run twice to mimic a retry.
insert into visits (user_id, id, shop_name, outcome, note, created_at)
  values (auth.uid(), '11111111-0000-0000-0000-000000000000', 'A shop', 'No order', '', now())
  on conflict (user_id, id) do nothing;
insert into visits (user_id, id, shop_name, outcome, note, created_at)
  values (auth.uid(), '11111111-0000-0000-0000-000000000000', 'A shop', 'No order', '', now())
  on conflict (user_id, id) do nothing;
select expect('sending a visit twice keeps one row', (select count(*) = 1 from visits));

select expect_error('cannot add a visit as someone else', '42501',
  $$insert into visits (user_id, id, shop_name, outcome, created_at) values ('bbbbbbbb-0000-0000-0000-000000000000', gen_random_uuid(), 'x', 'No order', now())$$);
select expect_error('cannot change a visit', '42501', $$update visits set note = 'x'$$);
select expect_error('cannot delete a visit', '42501', $$delete from visits$$);
select expect_error('cannot set received_at', '42501',
  $$insert into visits (user_id, id, shop_name, outcome, created_at, received_at) values (auth.uid(), gen_random_uuid(), 'x', 'No order', now(), now())$$);
select expect_error('blank shop name is refused', '23514',
  $$insert into visits (user_id, id, shop_name, outcome, created_at) values (auth.uid(), gen_random_uuid(), '  ', 'No order', now())$$);
select expect_error('unknown outcome is refused', '23514',
  $$insert into visits (user_id, id, shop_name, outcome, created_at) values (auth.uid(), gen_random_uuid(), 'x', 'Maybe', now())$$);

set request.jwt.claim.sub = 'bbbbbbbb-0000-0000-0000-000000000000';
select expect('another agent sees none of them', (select count(*) = 0 from visits));
insert into visits (user_id, id, shop_name, outcome, note, created_at)
  values (auth.uid(), '11111111-0000-0000-0000-000000000000', 'B shop', 'No order', '', now())
  on conflict (user_id, id) do nothing;
select expect('the same id from another agent is kept separately', (select count(*) = 1 and min(shop_name) = 'B shop' from visits));

set role anon;
set request.jwt.claim.sub = '';
select expect_error('signed-out users cannot read', '42501', 'select * from visits');
select expect_error('signed-out users cannot add', '42501',
  $$insert into visits (user_id, id, shop_name, outcome, created_at) values ('aaaaaaaa-0000-0000-0000-000000000000', gen_random_uuid(), 'x', 'No order', now())$$);
