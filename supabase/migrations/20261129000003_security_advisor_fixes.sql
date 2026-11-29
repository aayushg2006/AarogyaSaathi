-- Supabase security advisor fixes (2026-11-29).
-- 1. Pin search_path on the updated_at trigger function.
alter function public.set_updated_at() set search_path = '';

-- 2. Trigger-only SECURITY DEFINER functions must not be callable through /rest/v1/rpc.
--    Triggers still run them; only direct API calls are blocked.
revoke execute on function public.handle_new_user() from public, anon, authenticated;

do $$
begin
  -- Created by Supabase's "auto-enable RLS" project setting, not by our migrations.
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
             where n.nspname = 'public' and p.proname = 'rls_auto_enable') then
    execute 'revoke execute on function public.rls_auto_enable() from public, anon, authenticated';
  end if;
end $$;
