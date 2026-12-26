-- Run only against a fresh disposable local PostgreSQL database, never a
-- deployed Supabase project. Mock auth roles and claims inside a rollback.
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

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"app_metadata":{"subscription_tier":"pro"}}';
do $$
declare original uuid; changed uuid; recreated uuid; n integer;
begin
  if not row_security_active('public.canvas_states') then raise exception 'RLS not active; use a normal PostgreSQL server, not single-user mode'; end if;
  select count(*) into n from public.canvas_states;
  if n <> 1 then raise exception 'RLS leaked another account'; end if;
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
  update public.canvas_states set title='Foreign overwrite' where note_id='private';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'RLS allowed cross-account update'; end if;
  begin
    insert into public.canvas_states(user_id,note_id,title,state_json,created_at,updated_at)
      values (auth.uid(),'note','Duplicate','{}',now(),now());
    raise exception 'duplicate insert did not fail';
  exception when unique_violation then null;
  end;
  delete from public.canvas_states where note_id='note';
  -- Even if a client submits the previous token, the insert trigger replaces it.
  insert into public.canvas_states(user_id,note_id,title,state_json,created_at,updated_at,sync_revision)
    values(auth.uid(),'note','Recreated','{}',now(),now(),changed);
  select sync_revision into recreated from public.canvas_states where note_id='note';
  if recreated=original or recreated=changed then raise exception 'recreated row recycled revision'; end if;
end $$;
set local request.jwt.claims = '{"app_metadata":{"subscription_tier":"free"}}';
do $$
declare n integer;
begin
  select count(*) into n from public.canvas_states;
  if n <> 0 then raise exception 'free user read paid sync rows'; end if;
  begin
    insert into public.canvas_states(user_id,note_id,title,state_json,created_at,updated_at)
      values(auth.uid(),'free','Denied','{}',now(),now());
    raise exception 'free user was allowed to insert';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
rollback;
\echo 'Cloud sync UUID revision, stale write, collision, and RLS checks passed.'
