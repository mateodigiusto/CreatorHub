-- TheCreatorHub server (Supabase project knlkkdabdhficbzxtffb): the owner's desk.
-- Adds what the approve-after-the-call flow needs. Additive only: nothing is dropped or rewritten.
-- Apply before deploying the server function version 2026-12-02.15 (the function also works without it; the desk then shows empty).

-- a call request can be waiting, approved or declined
alter table public.studio_applications
  add column if not exists status text not null default 'new',
  add column if not exists invite_label text,
  add column if not exists approved_at timestamptz;
alter table public.studio_applications drop constraint if exists studio_applications_status_check;
alter table public.studio_applications add constraint studio_applications_status_check check (status in ('new', 'approved', 'declined'));

-- visitors can still ask for a call, but cannot mark themselves approved
drop policy if exists "front page visitors can ask for a demo call" on public.studio_applications;
create policy "front page visitors can ask for a demo call" on public.studio_applications
  for insert to anon with check (status = 'new' and invite_label is null and approved_at is null);

-- a key can be the owner's: it opens the desk
alter table public.studio_invites add column if not exists is_admin boolean not null default false;

-- every key with what it has used today and this month, for the desk only
create or replace function public.studio_admin_invites()
returns table(code_hash text, label text, username text, active boolean, daily_calls integer, monthly_cents integer, today_calls bigint, month_cents numeric, worker_seen_at timestamptz, created_at timestamptz, own_key boolean, is_admin boolean)
language sql security definer set search_path to 'public' as $$
  select i.code_hash, i.label, i.username, i.active, i.daily_calls, i.monthly_cents,
    (select count(*) from public.studio_usage u where u.code_hash = i.code_hash and u.at >= date_trunc('day', now())),
    (select coalesce(sum(u.cents), 0) from public.studio_usage u where u.code_hash = i.code_hash and u.at >= date_trunc('month', now())),
    i.worker_seen_at, i.created_at, i.claude_key_enc is not null, i.is_admin
  from public.studio_invites i
  order by i.created_at desc;
$$;
revoke all on function public.studio_admin_invites() from public, anon, authenticated;
grant execute on function public.studio_admin_invites() to service_role;

-- then, once: make the owner's own key an admin key (fill in the username the owner signs in with)
-- update public.studio_invites set is_admin = true where username = '<owner username>';
