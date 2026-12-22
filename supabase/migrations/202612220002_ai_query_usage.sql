create table if not exists public.ai_query_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  usage_month date not null,
  query_count integer not null default 0 check (query_count >= 0),
  primary key (user_id, usage_month)
);

alter table public.ai_query_usage enable row level security;
revoke all on public.ai_query_usage from anon, authenticated;
grant all on public.ai_query_usage to service_role;

create or replace function public.consume_ai_query(p_user_id uuid, p_monthly_limit integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_month date := date_trunc('month', now() at time zone 'UTC')::date;
  current_count integer;
begin
  if p_monthly_limit < 1 or p_monthly_limit > 1000 then
    raise exception 'invalid monthly limit';
  end if;

  insert into public.ai_query_usage (user_id, usage_month, query_count)
  values (p_user_id, current_month, 0)
  on conflict (user_id, usage_month) do nothing;

  select query_count into current_count
  from public.ai_query_usage
  where user_id = p_user_id and usage_month = current_month
  for update;

  if current_count >= p_monthly_limit then
    return jsonb_build_object('allowed', false, 'remaining', 0);
  end if;

  update public.ai_query_usage
  set query_count = current_count + 1
  where user_id = p_user_id and usage_month = current_month;

  return jsonb_build_object('allowed', true, 'remaining', p_monthly_limit - current_count - 1);
end;
$$;

revoke all on function public.consume_ai_query(uuid, integer) from public, anon, authenticated;
grant execute on function public.consume_ai_query(uuid, integer) to service_role;
