-- Owner's desk: show who is behind each key.
-- The list of keys now also carries a few fields from that person's setup (their profile document):
-- name, email, whether they are an editor or make their own content, who they edit for, handle, niche, and when they finished setup.
-- Only the service role may call it, as before.

drop function if exists public.studio_admin_invites();

create function public.studio_admin_invites()
returns table(
  code_hash text, label text, username text, active boolean, daily_calls integer, monthly_cents integer,
  today_calls bigint, month_cents numeric, worker_seen_at timestamptz, created_at timestamptz,
  own_key boolean, is_admin boolean, profile jsonb
)
language sql
security definer
set search_path to 'public'
as $$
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
      limit 1)
  from public.studio_invites i
  order by i.created_at desc;
$$;

revoke all on function public.studio_admin_invites() from public, anon, authenticated;
grant execute on function public.studio_admin_invites() to service_role;

notify pgrst, 'reload schema';
