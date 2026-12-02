-- TheCreatorHub server: the live activity of an edit. Additive. Applied 2026-12-02 as migration studio_job_activity.
alter table public.studio_jobs add column if not exists activity jsonb not null default '[]'::jsonb;
create or replace function public.studio_job_log(p_code_hash text, p_id uuid, p_events jsonb)
returns void language sql security definer set search_path to 'public' as $$
  update public.studio_jobs j
  set activity = (select coalesce(jsonb_agg(x.e order by x.ord), '[]'::jsonb)
                  from (select t.e, t.ord from jsonb_array_elements(coalesce(j.activity, '[]'::jsonb) || coalesce(p_events, '[]'::jsonb)) with ordinality as t(e, ord) order by t.ord desc limit 160) x)
  where j.id = p_id and j.code_hash = p_code_hash and j.status = 'working';
$$;
revoke all on function public.studio_job_log(text, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.studio_job_log(text, uuid, jsonb) to service_role;
