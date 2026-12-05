-- PlugMap: cable sort_order + line_color_id, RPC update.

alter table public.cables
  add column if not exists sort_order integer not null default 0,
  add column if not exists line_color_id text;

create index if not exists cables_user_sort_idx
  on public.cables (user_id, sort_order);

create or replace function public.replace_user_inventory(
  p_devices jsonb,
  p_cables jsonb,
  p_connections jsonb,
  p_updated_at timestamptz
)
returns void
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := (select auth.uid());
begin
  if uid is null then
    raise exception 'not authenticated';
  end if;

  insert into public.profiles (user_id)
  values (uid)
  on conflict (user_id) do update
    set updated_at = p_updated_at;

  insert into public.inventories (user_id, snapshot, updated_at)
  values (uid, '{}'::jsonb, p_updated_at)
  on conflict (user_id) do update
    set snapshot = '{}'::jsonb,
        updated_at = excluded.updated_at;

  delete from public.connections where user_id = uid;
  delete from public.cables where user_id = uid;
  delete from public.devices where user_id = uid;

  insert into public.devices (
    user_id, id, name, kind, io_role, memo, photo_path, updated_at
  )
  select
    uid,
    d ->> 'id',
    d ->> 'name',
    d ->> 'kind',
    d ->> 'ioRole',
    coalesce(d ->> 'memo', ''),
    nullif(d ->> 'photoPath', ''),
    p_updated_at
  from jsonb_array_elements(coalesce(p_devices, '[]'::jsonb)) as d
  where d ->> 'id' is not null;

  insert into public.cables (
    user_id, id, name, spec, length_cm, category, memo, photo_path,
    sort_order, line_color_id, updated_at
  )
  select
    uid,
    c ->> 'id',
    c ->> 'name',
    c ->> 'spec',
    (c ->> 'lengthCm')::integer,
    c ->> 'category',
    coalesce(c ->> 'memo', ''),
    nullif(c ->> 'photoPath', ''),
    coalesce((c ->> 'sortOrder')::integer, 0),
    nullif(c ->> 'lineColorId', ''),
    p_updated_at
  from jsonb_array_elements(coalesce(p_cables, '[]'::jsonb)) as c
  where c ->> 'id' is not null;

  insert into public.connections (
    user_id, id, left_device_id, cable_id, right_device_id, updated_at
  )
  select
    uid,
    l ->> 'id',
    nullif(l ->> 'leftDeviceId', ''),
    nullif(l ->> 'cableId', ''),
    nullif(l ->> 'rightDeviceId', ''),
    p_updated_at
  from jsonb_array_elements(coalesce(p_connections, '[]'::jsonb)) as l
  where l ->> 'id' is not null;
end;
$$;

revoke all on function public.replace_user_inventory(jsonb, jsonb, jsonb, timestamptz) from public;
grant execute on function public.replace_user_inventory(jsonb, jsonb, jsonb, timestamptz)
  to authenticated;
grant execute on function public.replace_user_inventory(jsonb, jsonb, jsonb, timestamptz)
  to service_role;
