-- Atomic quota, abuse, and provider-usage controls for recipe imports.
-- Defaults are intentionally conservative and can be adjusted by an operator
-- in the hosted Development project before enabling production imports.

create table if not exists public.recipe_import_policy (
  id integer primary key check (id = 1),
  enabled boolean not null default true,
  max_daily_imports integer not null default 5 check (max_daily_imports > 0),
  max_monthly_imports integer not null default 50 check (max_monthly_imports >= max_daily_imports),
  max_daily_bytes bigint not null default 52428800 check (max_daily_bytes > 0),
  max_concurrent_imports integer not null default 1 check (max_concurrent_imports > 0),
  rate_limit_seconds integer not null default 60 check (rate_limit_seconds > 0),
  max_queue_depth integer not null default 3 check (max_queue_depth > 0),
  input_cost_per_million_usd numeric(12, 6),
  output_cost_per_million_usd numeric(12, 6),
  updated_at timestamptz not null default timezone('utc', now())
);

insert into public.recipe_import_policy (id)
values (1)
on conflict (id) do nothing;

create table if not exists public.recipe_import_usage (
  id bigint generated always as identity primary key,
  import_id uuid not null unique references public.recipe_imports(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  byte_size bigint not null check (byte_size > 0),
  status text not null check (status in ('reserved', 'succeeded', 'failed', 'released', 'denied')),
  decision_code text,
  provider_called boolean not null default false,
  provider_http_status integer,
  provider_request_id text,
  provider_call_count integer not null default 0 check (provider_call_count >= 0),
  input_tokens integer,
  output_tokens integer,
  total_tokens integer,
  estimated_cost_usd numeric(12, 6),
  processing_ms integer,
  created_at timestamptz not null default timezone('utc', now()),
  settled_at timestamptz
);

create index if not exists recipe_import_usage_user_created_idx
on public.recipe_import_usage (user_id, created_at desc)
where status <> 'released';

create index if not exists recipe_import_usage_active_idx
on public.recipe_import_usage (user_id, status)
where status = 'reserved';

alter table public.recipe_import_policy enable row level security;
alter table public.recipe_import_usage enable row level security;
revoke all on public.recipe_import_policy from public, anon, authenticated;
revoke all on public.recipe_import_usage from public, anon, authenticated;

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

  select count(*)::integer into active_count
  from public.recipe_import_usage
  where user_id = p_user_id and status = 'reserved';

  select count(*)::integer into queued_count
  from public.recipe_imports
  where user_id = p_user_id and status in ('queued', 'processing');

  decision_code := case
    when not policy_row.enabled then 'imports_disabled'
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

create or replace function public.record_recipe_import_provider_attempt(
  p_import_id uuid,
  p_http_status integer,
  p_provider_request_id text default null
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.recipe_import_usage
  set provider_called = true,
      provider_http_status = p_http_status,
      provider_request_id = left(p_provider_request_id, 200),
      provider_call_count = provider_call_count + 1
  where import_id = p_import_id and status = 'reserved';
  return found;
end;
$$;

create or replace function public.settle_recipe_import_usage(
  p_import_id uuid,
  p_status text,
  p_input_tokens integer default null,
  p_output_tokens integer default null,
  p_total_tokens integer default null,
  p_estimated_cost_usd numeric default null,
  p_processing_ms integer default null,
  p_decision_code text default null
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.recipe_import_usage
  set status = case when p_status in ('succeeded', 'failed', 'released') then p_status else 'failed' end,
      input_tokens = p_input_tokens,
      output_tokens = p_output_tokens,
      total_tokens = p_total_tokens,
      estimated_cost_usd = p_estimated_cost_usd,
      processing_ms = p_processing_ms,
      decision_code = coalesce(p_decision_code, decision_code),
      settled_at = timezone('utc', now())
  where import_id = p_import_id and status = 'reserved';
  return found;
end;
$$;

revoke all on function public.reserve_recipe_import_usage(uuid, uuid, bigint) from public, anon, authenticated;
revoke all on function public.record_recipe_import_provider_attempt(uuid, integer, text) from public, anon, authenticated;
revoke all on function public.settle_recipe_import_usage(uuid, text, integer, integer, integer, numeric, integer, text) from public, anon, authenticated;
grant execute on function public.reserve_recipe_import_usage(uuid, uuid, bigint) to service_role;
grant execute on function public.record_recipe_import_provider_attempt(uuid, integer, text) to service_role;
grant execute on function public.settle_recipe_import_usage(uuid, text, integer, integer, integer, numeric, integer, text) to service_role;
