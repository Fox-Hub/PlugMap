-- Fix for existing projects that created inventories without GRANTs.
-- Run this in Supabase SQL Editor if sync shows:
--   permission denied for table inventories
grant select, insert, update on table public.inventories to authenticated;
grant select, insert, update on table public.inventories to service_role;
