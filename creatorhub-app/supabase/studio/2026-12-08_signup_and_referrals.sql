-- TheCreatorHub server (Supabase project knlkkdabdhficbzxtffb): signing up alone with Google, referral links, and following setup from the owner's desk.
-- Additive only. Apply before deploying server function version 2026-12-08.22.

-- where an account came from, its own referral code, and whose link brought it in
alter table public.studio_invites
  add column if not exists source text not null default 'invite',
  add column if not exists ref_code text,
  add column if not exists referred_by text;
create unique index if not exists studio_invites_ref_code on public.studio_invites (ref_code) where ref_code is not null;
create index if not exists studio_invites_referred_by on public.studio_invites (referred_by) where referred_by is not null;
create index if not exists studio_invites_source_created on public.studio_invites (source, created_at);

-- the desk list also says: how the account started, who referred it, how many it referred, where it is in setup, and how many edits it has run
drop function if exists public.studio_admin_invites();
create function public.studio_admin_invites()
returns table(code_hash text, label text, username text, active boolean, daily_calls integer, monthly_cents integer, today_calls bigint, month_cents numeric, worker_seen_at timestamptz, created_at timestamptz, own_key boolean, is_admin boolean, profile jsonb, invite_email text, google_email text,
  source text, ref_code text, referred_by_name text, referrals bigint, onboarding jsonb, edits bigint)
language sql security definer set search_path to 'public' as $$
  select i.code_hash, i.label, i.username, i.active, i.daily_calls, i.monthly_cents,
    (select count(*) from public.studio_usage u where u.code_hash = i.code_hash and u.at >= date_trunc('day', now())),
    (select coalesce(sum(u.cents), 0) from public.studio_usage u where u.code_hash = i.code_hash and u.at >= date_trunc('month', now())),
    i.worker_seen_at, i.created_at, i.claude_key_enc is not null, i.is_admin,
    (select jsonb_build_object(
        'name', left(d.body->>'name', 80), 'email', left(d.body->>'email', 120), 'role', left(d.body->>'role', 12),
        'client', left(d.body->>'client', 80), 'handle', left(d.body->>'handle', 40), 'niche', left(d.body->>'niche', 160),
        'createdAt', d.body->>'createdAt', 'onboardedAt', d.body->>'onboardedAt')
      from public.studio_docs d
      where d.code_hash = i.code_hash and d.path = 'profile' and not d.deleted and jsonb_typeof(d.body) = 'object'
      limit 1),
    i.invite_email, case when i.google_sub is not null then i.google_email end,
    i.source, i.ref_code,
    (select coalesce(r.username, r.label) from public.studio_invites r where r.code_hash = i.referred_by),
    (select count(*) from public.studio_invites r where r.referred_by = i.code_hash),
    (select jsonb_build_object('step', d.body->'step', 'steps', d.body->'steps', 'at', d.body->>'at')
      from public.studio_docs d
      where d.code_hash = i.code_hash and d.path = 'onboarding' and not d.deleted and jsonb_typeof(d.body) = 'object'
      limit 1),
    (select count(*) from public.studio_jobs j where j.code_hash = i.code_hash and j.kind = 'edit')
  from public.studio_invites i
  order by i.created_at desc;
$$;
revoke all on function public.studio_admin_invites() from public, anon, authenticated;
grant execute on function public.studio_admin_invites() to service_role;
notify pgrst, 'reload schema';
