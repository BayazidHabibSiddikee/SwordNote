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
    return jsonb_build_object(
      'allowed', false,
      'remaining', 0,
      'usage_month', current_month
    );
  end if;

  update public.ai_query_usage
  set query_count = current_count + 1
  where user_id = p_user_id and usage_month = current_month;

  return jsonb_build_object(
    'allowed', true,
    'remaining', p_monthly_limit - current_count - 1,
    'usage_month', current_month
  );
end;
$$;

revoke all on function public.consume_ai_query(uuid, integer)
from public, anon, authenticated;
grant execute on function public.consume_ai_query(uuid, integer) to service_role;

create or replace function public.release_ai_query(p_user_id uuid, p_usage_month date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  released_count integer;
begin
  update public.ai_query_usage
  set query_count = query_count - 1
  where user_id = p_user_id
    and usage_month = p_usage_month
    and query_count > 0;

  get diagnostics released_count = row_count;
  return jsonb_build_object('released', released_count = 1);
end;
$$;

revoke all on function public.release_ai_query(uuid, date)
from public, anon, authenticated;
grant execute on function public.release_ai_query(uuid, date) to service_role;
