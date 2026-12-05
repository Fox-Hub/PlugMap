-- Fix: direct DELETE on storage.objects is blocked by storage.protect_delete().
-- Remove Storage cleanup from SQL; the app deletes via Storage API first,
-- then this RPC deletes auth.users (related rows cascade).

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
