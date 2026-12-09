-- Shared free-tier safety cap for the Gemini project allowance.

alter table public.recipe_import_policy
  add column if not exists max_global_monthly_imports integer not null default 3000
  check (max_global_monthly_imports > 0);

update public.recipe_import_policy
set max_global_monthly_imports = 3000,
    updated_at = timezone('utc', now())
where id = 1;

create or replace function public.reserve_recipe_import_usage(
  p_import_id uuid,
  p_user_id uuid,
  p_byte_size bigint
)
returns table (allowed boolean, decision_code text, usage_id bigint)
language plpgsql
security definer
set search_path = public
as $$
declare
  policy_row public.recipe_import_policy;
  existing_row public.recipe_import_usage;
  daily_count integer;
  monthly_count integer;
  global_monthly_count integer;
  daily_bytes bigint;
  active_count integer;
  queued_count integer;
begin
  select * into policy_row from public.recipe_import_policy where id = 1 for update;

  select * into existing_row
  from public.recipe_import_usage
  where import_id = p_import_id
  for update;

  if found then
    if existing_row.status in ('failed', 'released') then
      update public.recipe_import_usage
      set status = 'reserved', decision_code = 'reserved_retry', settled_at = null
      where id = existing_row.id;
      return query select true, 'reserved_retry'::text, existing_row.id;
      return;
    end if;
    return query select existing_row.status <> 'denied', coalesce(existing_row.decision_code, 'already_reserved'), existing_row.id;
    return;
  end if;

  if not exists (
    select 1 from public.recipe_imports
    where id = p_import_id and user_id = p_user_id and status in ('queued', 'processing')
  ) then
    insert into public.recipe_import_usage (import_id, user_id, byte_size, status, decision_code)
    values (p_import_id, p_user_id, p_byte_size, 'denied', 'import_not_eligible')
    returning id into usage_id;
    return query select false, 'import_not_eligible'::text, usage_id;
    return;
  end if;

  select count(*)::integer, coalesce(sum(byte_size), 0)::bigint
  into daily_count, daily_bytes
  from public.recipe_import_usage
  where user_id = p_user_id
    and status in ('reserved', 'succeeded', 'failed')
    and created_at >= date_trunc('day', timezone('utc', now()));

  select count(*)::integer into monthly_count
  from public.recipe_import_usage
  where user_id = p_user_id
    and status in ('reserved', 'succeeded', 'failed')
    and created_at >= date_trunc('month', timezone('utc', now()));

  select count(*)::integer into global_monthly_count
  from public.recipe_import_usage
  where status in ('reserved', 'succeeded', 'failed')
    and created_at >= date_trunc('month', timezone('utc', now()));

  select count(*)::integer into active_count
  from public.recipe_import_usage
  where user_id = p_user_id and status = 'reserved';

  select count(*)::integer into queued_count
  from public.recipe_imports
  where user_id = p_user_id and status in ('queued', 'processing');

  decision_code := case
    when not policy_row.enabled then 'imports_disabled'
    when global_monthly_count >= policy_row.max_global_monthly_imports then 'global_monthly_quota_exceeded'
    when p_byte_size <= 0 or p_byte_size > 10485760 then 'file_size_limit'
    when daily_count >= policy_row.max_daily_imports then 'daily_quota_exceeded'
    when monthly_count >= policy_row.max_monthly_imports then 'monthly_quota_exceeded'
    when daily_bytes + p_byte_size > policy_row.max_daily_bytes then 'daily_bytes_exceeded'
    when active_count >= policy_row.max_concurrent_imports then 'concurrent_limit_exceeded'
    when queued_count > policy_row.max_queue_depth then 'queue_limit_exceeded'
    when exists (
      select 1 from public.recipe_import_usage
      where user_id = p_user_id
        and status in ('reserved', 'succeeded', 'failed')
        and created_at >= timezone('utc', now()) - make_interval(secs => policy_row.rate_limit_seconds)
    ) then 'rate_limit_exceeded'
    else null
  end;

  if decision_code is not null then
    insert into public.recipe_import_usage (import_id, user_id, byte_size, status, decision_code)
    values (p_import_id, p_user_id, p_byte_size, 'denied', decision_code)
    returning id into usage_id;
    return query select false, decision_code, usage_id;
    return;
  end if;

  insert into public.recipe_import_usage (import_id, user_id, byte_size, status, decision_code)
  values (p_import_id, p_user_id, p_byte_size, 'reserved', 'reserved')
  returning id into usage_id;
  return query select true, 'reserved'::text, usage_id;
end;
$$;

revoke all on function public.reserve_recipe_import_usage(uuid, uuid, bigint) from public, anon, authenticated;
grant execute on function public.reserve_recipe_import_usage(uuid, uuid, bigint) to service_role;
