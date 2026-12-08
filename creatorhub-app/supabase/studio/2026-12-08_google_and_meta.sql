-- TheCreatorHub server (Supabase project knlkkdabdhficbzxtffb): signing in with Google, and the Facebook / Instagram connection.
-- Additive only. Apply before deploying server function version 2026-12-08.21.
-- (An earlier draft, 2026-12-02_google_login.sql, was never applied; this file covers it.)
--
-- Also needed, by hand in the dashboards:
--   Google:  Authentication → Providers → Google switched on with an OAuth client ID and secret;
--            Authentication → URL configuration → Redirect URLs: https://thecreatorhub.app/app/**
--   Meta:    function secrets META_APP_ID and META_APP_SECRET.

-- An account can be tied to one Google account. The key is kept sealed (AES-GCM, secret only in the function's environment)
-- so that a Google sign-in can hand it to the app. invite_email is the address the owner made the access for.
alter table public.studio_invites
  add column if not exists google_sub text,
  add column if not exists google_email text,
  add column if not exists code_enc text,
  add column if not exists invite_email text;
create unique index if not exists studio_invites_google_sub on public.studio_invites (google_sub) where google_sub is not null;
create index if not exists studio_invites_invite_email on public.studio_invites (invite_email) where invite_email is not null;

-- One Facebook connection per account. The token is sealed the same way and never leaves the server.
create table if not exists public.studio_meta (
  code_hash text primary key,
  fb_user_id text not null,
  fb_name text not null default '',
  token_enc text not null,
  expires_at timestamptz,
  accounts jsonb not null default '[]'::jsonb,
  scopes text not null default '',
  connected_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists studio_meta_fb_user on public.studio_meta (fb_user_id);
alter table public.studio_meta enable row level security;
revoke all on table public.studio_meta from anon, authenticated;

-- The owner's desk also shows the email an access was made for, and the Google account that is connected.
drop function if exists public.studio_admin_invites();
create function public.studio_admin_invites()
returns table(code_hash text, label text, username text, active boolean, daily_calls integer, monthly_cents integer, today_calls bigint, month_cents numeric, worker_seen_at timestamptz, created_at timestamptz, own_key boolean, is_admin boolean, profile jsonb, invite_email text, google_email text)
language sql security definer set search_path to 'public' as $$
  select i.code_hash, i.label, i.username, i.active, i.daily_calls, i.monthly_cents,
    (select count(*) from public.studio_usage u where u.code_hash = i.code_hash and u.at >= date_trunc('day', now())),
    (select coalesce(sum(u.cents), 0) from public.studio_usage u where u.code_hash = i.code_hash and u.at >= date_trunc('month', now())),
    i.worker_seen_at, i.created_at, i.claude_key_enc is not null, i.is_admin,
    (select jsonb_build_object(
        'name', left(d.body->>'name', 80), 'email', left(d.body->>'email', 120), 'role', left(d.body->>'role', 12),
        'client', left(d.body->>'client', 80), 'handle', left(d.body->>'handle', 40), 'niche', left(d.body->>'niche', 160),
        'createdAt', d.body->>'createdAt')
      from public.studio_docs d
      where d.code_hash = i.code_hash and d.path = 'profile' and not d.deleted and jsonb_typeof(d.body) = 'object'
      limit 1),
    i.invite_email, case when i.google_sub is not null then i.google_email end
  from public.studio_invites i
  order by i.created_at desc;
$$;
revoke all on function public.studio_admin_invites() from public, anon, authenticated;
grant execute on function public.studio_admin_invites() to service_role;
notify pgrst, 'reload schema';
