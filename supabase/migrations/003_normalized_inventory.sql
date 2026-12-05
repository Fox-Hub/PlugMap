-- PlugMap: normalize inventory into profiles / devices / cables / connections.
-- Spares remain derived (cables not referenced by an active connection).

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

grant select, insert, update on table public.profiles to authenticated;
grant select, insert, update, delete on table public.profiles to service_role;

alter table public.profiles enable row level security;

drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
  on public.profiles
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles
  for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles
  for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Auto-create a profile row when a user signs up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (user_id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', split_part(new.email, '@', 1))
  )
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Trigger-only: do not expose via Data API RPC.
revoke all on function public.handle_new_user() from public;
revoke all on function public.handle_new_user() from anon;
revoke all on function public.handle_new_user() from authenticated;

-- ---------------------------------------------------------------------------
-- devices
-- ---------------------------------------------------------------------------
create table if not exists public.devices (
  user_id uuid not null references auth.users (id) on delete cascade,
  id text not null,
  name text not null,
  kind text not null,
  io_role text not null check (io_role in ('output', 'input', 'io')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists devices_user_id_idx on public.devices (user_id);

grant select, insert, update, delete on table public.devices to authenticated;
grant select, insert, update, delete on table public.devices to service_role;

alter table public.devices enable row level security;

drop policy if exists "devices_select_own" on public.devices;
create policy "devices_select_own"
  on public.devices for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "devices_insert_own" on public.devices;
create policy "devices_insert_own"
  on public.devices for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "devices_update_own" on public.devices;
create policy "devices_update_own"
  on public.devices for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "devices_delete_own" on public.devices;
create policy "devices_delete_own"
  on public.devices for delete to authenticated
  using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- cables
-- ---------------------------------------------------------------------------
create table if not exists public.cables (
  user_id uuid not null references auth.users (id) on delete cascade,
  id text not null,
  name text not null,
  spec text not null,
  length_cm integer not null check (length_cm > 0),
  category text not null check (category in ('usb', 'hdmi', 'display', 'audio', 'power', 'other')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists cables_user_id_idx on public.cables (user_id);

grant select, insert, update, delete on table public.cables to authenticated;
grant select, insert, update, delete on table public.cables to service_role;

alter table public.cables enable row level security;

drop policy if exists "cables_select_own" on public.cables;
create policy "cables_select_own"
  on public.cables for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "cables_insert_own" on public.cables;
create policy "cables_insert_own"
  on public.cables for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "cables_update_own" on public.cables;
create policy "cables_update_own"
  on public.cables for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "cables_delete_own" on public.cables;
create policy "cables_delete_own"
  on public.cables for delete to authenticated
  using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- connections
-- ---------------------------------------------------------------------------
create table if not exists public.connections (
  user_id uuid not null references auth.users (id) on delete cascade,
  id text not null,
  left_device_id text,
  cable_id text,
  right_device_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, id),
  foreign key (user_id, left_device_id)
    references public.devices (user_id, id)
    on delete set null,
  foreign key (user_id, right_device_id)
    references public.devices (user_id, id)
    on delete set null,
  foreign key (user_id, cable_id)
    references public.cables (user_id, id)
    on delete set null
);

create index if not exists connections_user_id_idx on public.connections (user_id);
create index if not exists connections_left_device_idx
  on public.connections (user_id, left_device_id);
create index if not exists connections_right_device_idx
  on public.connections (user_id, right_device_id);
create index if not exists connections_cable_idx
  on public.connections (user_id, cable_id);

grant select, insert, update, delete on table public.connections to authenticated;
grant select, insert, update, delete on table public.connections to service_role;

alter table public.connections enable row level security;

drop policy if exists "connections_select_own" on public.connections;
create policy "connections_select_own"
  on public.connections for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "connections_insert_own" on public.connections;
create policy "connections_insert_own"
  on public.connections for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "connections_update_own" on public.connections;
create policy "connections_update_own"
  on public.connections for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "connections_delete_own" on public.connections;
create policy "connections_delete_own"
  on public.connections for delete to authenticated
  using ((select auth.uid()) = user_id);

-- inventories keeps sync clock; snapshot is no longer the source of truth.
alter table public.inventories
  alter column snapshot set default '{}'::jsonb;

grant delete on table public.inventories to authenticated;
grant delete on table public.inventories to service_role;

drop policy if exists "inventories_delete_own" on public.inventories;
create policy "inventories_delete_own"
  on public.inventories for delete to authenticated
  using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Seed profiles for existing auth users
-- ---------------------------------------------------------------------------
insert into public.profiles (user_id, display_name)
select
  u.id,
  coalesce(
    u.raw_user_meta_data ->> 'full_name',
    u.raw_user_meta_data ->> 'name',
    split_part(u.email, '@', 1)
  )
from auth.users u
on conflict (user_id) do nothing;

-- ---------------------------------------------------------------------------
-- Migrate JSON snapshots into normalized tables
-- ---------------------------------------------------------------------------
insert into public.devices (user_id, id, name, kind, io_role, updated_at)
select
  i.user_id,
  d ->> 'id',
  d ->> 'name',
  d ->> 'kind',
  d ->> 'ioRole',
  i.updated_at
from public.inventories i
cross join lateral jsonb_array_elements(coalesce(i.snapshot -> 'devices', '[]'::jsonb)) as d
where d ->> 'id' is not null
on conflict (user_id, id) do nothing;

insert into public.cables (user_id, id, name, spec, length_cm, category, updated_at)
select
  i.user_id,
  c ->> 'id',
  c ->> 'name',
  c ->> 'spec',
  (c ->> 'lengthCm')::integer,
  c ->> 'category',
  i.updated_at
from public.inventories i
cross join lateral jsonb_array_elements(coalesce(i.snapshot -> 'cables', '[]'::jsonb)) as c
where c ->> 'id' is not null
on conflict (user_id, id) do nothing;

insert into public.connections (
  user_id, id, left_device_id, cable_id, right_device_id, updated_at
)
select
  i.user_id,
  l ->> 'id',
  nullif(l ->> 'leftDeviceId', ''),
  nullif(l ->> 'cableId', ''),
  nullif(l ->> 'rightDeviceId', ''),
  i.updated_at
from public.inventories i
cross join lateral jsonb_array_elements(coalesce(i.snapshot -> 'connections', '[]'::jsonb)) as l
where l ->> 'id' is not null
on conflict (user_id, id) do nothing;

update public.inventories
set snapshot = '{}'::jsonb;

-- ---------------------------------------------------------------------------
-- Atomic replace for sync (SECURITY INVOKER + RLS)
-- ---------------------------------------------------------------------------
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

  insert into public.devices (user_id, id, name, kind, io_role, updated_at)
  select
    uid,
    d ->> 'id',
    d ->> 'name',
    d ->> 'kind',
    d ->> 'ioRole',
    p_updated_at
  from jsonb_array_elements(coalesce(p_devices, '[]'::jsonb)) as d
  where d ->> 'id' is not null;

  insert into public.cables (user_id, id, name, spec, length_cm, category, updated_at)
  select
    uid,
    c ->> 'id',
    c ->> 'name',
    c ->> 'spec',
    (c ->> 'lengthCm')::integer,
    c ->> 'category',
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
