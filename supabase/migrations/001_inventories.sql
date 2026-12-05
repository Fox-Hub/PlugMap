-- PlugMap: one inventory snapshot document per auth user.
create table if not exists public.inventories (
  user_id uuid primary key references auth.users (id) on delete cascade,
  snapshot jsonb not null,
  updated_at timestamptz not null default now()
);

-- API roles need table privileges in addition to RLS policies.
grant select, insert, update on table public.inventories to authenticated;
grant select, insert, update on table public.inventories to service_role;

alter table public.inventories enable row level security;

drop policy if exists "inventories_select_own" on public.inventories;
create policy "inventories_select_own"
  on public.inventories
  for select
  using (auth.uid() = user_id);

drop policy if exists "inventories_insert_own" on public.inventories;
create policy "inventories_insert_own"
  on public.inventories
  for insert
  with check (auth.uid() = user_id);

drop policy if exists "inventories_update_own" on public.inventories;
create policy "inventories_update_own"
  on public.inventories
  for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
