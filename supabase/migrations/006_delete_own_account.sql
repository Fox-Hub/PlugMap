-- PlugMap: authenticated user can delete their own account + cloud data.
-- Table rows cascade from auth.users.
-- Storage objects must be removed via Storage API in the app first
-- (direct DELETE on storage.objects is blocked by storage.protect_delete).

create or replace function public.delete_own_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := (select auth.uid());
begin
  if uid is null then
    raise exception 'not authenticated';
  end if;

  delete from auth.users
  where id = uid;
end;
$$;

revoke all on function public.delete_own_account() from public;
revoke all on function public.delete_own_account() from anon;
grant execute on function public.delete_own_account() to authenticated;
grant execute on function public.delete_own_account() to service_role;
