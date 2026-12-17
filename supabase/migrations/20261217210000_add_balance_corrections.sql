-- What a shop already owed, or a correction to a wrong balance. Recorded on a
-- visit like everything else, so it can be traced and nothing is rewritten.
alter table public.visits
  add column adjustment_paise bigint not null default 0;

grant insert (adjustment_paise) on public.visits to authenticated;
