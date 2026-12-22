create table if not exists public.canvas_states (
  user_id uuid not null references auth.users (id) on delete cascade,
  note_id text not null,
  title text not null,
  state_json jsonb not null,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  primary key (user_id, note_id)
);

alter table public.canvas_states enable row level security;
revoke all on public.canvas_states from anon;
grant select, insert, update, delete on public.canvas_states to authenticated;

create or replace function public.has_active_swordnote_pro()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select
    (auth.jwt() -> 'app_metadata' ->> 'subscription_tier') = 'pro'
    and (
      auth.jwt() -> 'app_metadata' ->> 'subscription_expires_at' is null
      or (auth.jwt() -> 'app_metadata' ->> 'subscription_expires_at')::timestamptz > now()
    );
$$;
revoke all on function public.has_active_swordnote_pro() from public;
grant execute on function public.has_active_swordnote_pro() to authenticated;

create policy "Pro users can read their own canvas states"
on public.canvas_states
for select
to authenticated
using (user_id = (select auth.uid()) and (select public.has_active_swordnote_pro()));

create policy "Pro users can create their own canvas states"
on public.canvas_states
for insert
to authenticated
with check (user_id = (select auth.uid()) and (select public.has_active_swordnote_pro()));

create policy "Pro users can update their own canvas states"
on public.canvas_states
for update
to authenticated
using (user_id = (select auth.uid()) and (select public.has_active_swordnote_pro()))
with check (user_id = (select auth.uid()) and (select public.has_active_swordnote_pro()));

create policy "Pro users can delete their own canvas states"
on public.canvas_states
for delete
to authenticated
using (user_id = (select auth.uid()) and (select public.has_active_swordnote_pro()));
