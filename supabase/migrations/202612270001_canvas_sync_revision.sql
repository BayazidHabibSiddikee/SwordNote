-- Additive optimistic concurrency guard. Each row receives an opaque random revision; even delete/recreate
-- cannot recycle the observed token.
-- RLS policies and entitlement checks remain unchanged.
alter table public.canvas_states
  add column if not exists sync_revision uuid not null default pg_catalog.gen_random_uuid();

create or replace function public.bump_canvas_sync_revision()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  new.sync_revision := pg_catalog.gen_random_uuid();
  return new;
end;
$$;

drop trigger if exists canvas_states_bump_sync_revision on public.canvas_states;
create trigger canvas_states_bump_sync_revision
before insert or update on public.canvas_states
for each row execute function public.bump_canvas_sync_revision();
