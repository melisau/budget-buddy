-- Keep the row-level security helper functions out of the public API.
--
-- current_app_user_id() and is_accepted_family_member() are SECURITY DEFINER
-- helpers that only the RLS policies need. In the public schema PostgREST also
-- serves them as /rest/v1/rpc/..., so any signed-in user could call
-- is_accepted_family_member() with other people's IDs and learn who belongs to
-- which family group. The Supabase security advisor flags both.
--
-- Moving them to a schema that PostgREST does not serve closes that route.
-- Policies refer to functions by their internal ID, not their name, so every
-- existing policy keeps working without being recreated. The `authenticated`
-- role still needs USAGE on the schema and EXECUTE on the functions, because
-- policies run as the requesting role.
--
-- New policies must call private.current_app_user_id() and
-- private.is_accepted_family_member(...).

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated, service_role;

do $$
begin
  if to_regprocedure('public.current_app_user_id()') is not null then
    alter function public.current_app_user_id() set schema private;
  end if;
  if to_regprocedure('public.is_accepted_family_member(uuid, uuid)') is not null then
    alter function public.is_accepted_family_member(uuid, uuid) set schema private;
  end if;
end
$$;

revoke all on function private.current_app_user_id() from public, anon;
revoke all on function private.is_accepted_family_member(uuid, uuid) from public, anon;
grant execute on function private.current_app_user_id() to authenticated, service_role;
grant execute on function private.is_accepted_family_member(uuid, uuid) to authenticated, service_role;

-- rls_auto_enable() is an event-trigger function that the Supabase dashboard
-- can create; these migrations never made it, so it may not exist. It cannot
-- run as an RPC call anyway, but anon and authenticated have no reason to hold
-- EXECUTE on it. Event triggers do not check EXECUTE when they fire.
do $$
begin
  if to_regprocedure('public.rls_auto_enable()') is not null then
    execute 'revoke all on function public.rls_auto_enable() from public, anon, authenticated';
  end if;
end
$$;

-- public.sync_authenticated_user() stays callable by `authenticated` on
-- purpose: the app calls it after sign-in (lib/auth/app-user.ts), and it only
-- acts on the caller's own verified identity. The advisor warning for it is
-- expected.
