-- Run only against a fresh disposable local PostgreSQL database, never a
-- deployed Supabase project. Tests the revision engine in a rollback;
-- RLS behavior has a separate normal-server fixture.
\set ON_ERROR_STOP on
begin;
create schema auth;
create role anon;
create role authenticated;
grant usage on schema auth to authenticated;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create function auth.jwt() returns jsonb language sql stable
as $$ select coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb, '{}'::jsonb) $$;
insert into auth.users values ('00000000-0000-4000-8000-000000000001'), ('00000000-0000-4000-8000-000000000002');

\ir ../../supabase/migrations/202612220001_canvas_states.sql
insert into public.canvas_states(user_id,note_id,title,state_json,created_at,updated_at) values
('00000000-0000-4000-8000-000000000001','note','Original A','{}',now(),now()),
('00000000-0000-4000-8000-000000000002','private','Original B','{}',now(),now());
\ir ../../supabase/migrations/202612270001_canvas_sync_revision.sql

do $$
declare original uuid; changed uuid; recreated uuid; n integer;
begin
  select sync_revision into original from public.canvas_states where note_id='note';
  if original is null then raise exception 'old row missing revision'; end if;
  update public.canvas_states set title='New A' where note_id='note' and sync_revision=original;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'valid compare and swap failed'; end if;
  select sync_revision into changed from public.canvas_states where note_id='note';
  if original=changed then raise exception 'revision did not change'; end if;
  update public.canvas_states set title='Stale edit' where note_id='note' and sync_revision=original;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'stale compare and swap overwrote row'; end if;
  begin
    insert into public.canvas_states(user_id,note_id,title,state_json,created_at,updated_at)
      values ('00000000-0000-4000-8000-000000000001'::uuid,'note','Duplicate','{}',now(),now());
    raise exception 'duplicate insert did not fail';
  exception when unique_violation then null;
  end;
  delete from public.canvas_states where note_id='note';
  -- Even if a client submits the previous token, the insert trigger replaces it.
  insert into public.canvas_states(user_id,note_id,title,state_json,created_at,updated_at,sync_revision)
    values('00000000-0000-4000-8000-000000000001'::uuid,'note','Recreated','{}',now(),now(),changed);
  select sync_revision into recreated from public.canvas_states where note_id='note';
  if recreated=original or recreated=changed then raise exception 'recreated row recycled revision'; end if;
end $$;
rollback;
\echo 'Cloud sync UUID revision, stale write, and duplicate/recreation checks passed.'
