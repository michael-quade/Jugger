-- Keepalive heartbeat: make public.ping() perform a real table write.
--
-- The previous ping() was `select 'pong'`, which never touches a table. Even
-- with the GitHub Action calling it daily, Supabase still flagged the project
-- as inactive. Upserting a single heartbeat row produces genuine database
-- activity (a write + WAL) on every ping.

create table if not exists public.keepalive (
  id         int primary key default 1 check (id = 1),  -- single row only
  pinged_at  timestamptz not null default now(),
  ping_count bigint not null default 0
);

alter table public.keepalive enable row level security;
-- No policies: anon/authenticated cannot read or write the table directly.
-- Only the security-definer ping() below touches it.
revoke all on table public.keepalive from anon, authenticated;

create or replace function public.ping()
returns text
language sql
security definer
set search_path = ''
as $$
  insert into public.keepalive (id, pinged_at, ping_count)
  values (1, now(), 1)
  on conflict (id) do update
    set pinged_at  = excluded.pinged_at,
        ping_count = public.keepalive.ping_count + 1;
  select 'pong';
$$;

grant execute on function public.ping() to anon, authenticated;
