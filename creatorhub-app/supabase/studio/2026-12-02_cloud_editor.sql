-- TheCreatorHub server (Supabase project knlkkdabdhficbzxtffb): the cloud editor.
-- Additive. Apply before deploying server function version 2026-12-02.16.

-- where uploaded clips and finished cloud edits live: private, reached only through short-lived signed links
insert into storage.buckets (id, name, public) values ('studio-footage', 'studio-footage', false) on conflict (id) do nothing;

-- the creator's own Claude Code never takes an edit meant for the cloud editor
create or replace function public.studio_job_claim(p_code_hash text)
returns setof studio_jobs language sql security definer set search_path to 'public' as $$
  update public.studio_jobs j set status = 'working', progress = 'Claude Code picked this up', updated_at = now()
  where j.id = (select q.id from public.studio_jobs q where q.code_hash = p_code_hash and q.status = 'queued' and coalesce(q.payload->>'where', '') <> 'cloud' order by q.created_at limit 1 for update skip locked)
  returning j.*;
$$;

-- the cloud editor takes the oldest waiting cloud edit, whoever it belongs to
create or replace function public.studio_cloud_claim()
returns setof studio_jobs language sql security definer set search_path to 'public' as $$
  update public.studio_jobs j set status = 'working', progress = 'The cloud editor picked this up', updated_at = now()
  where j.id = (select q.id from public.studio_jobs q where q.status = 'queued' and q.kind = 'edit' and q.payload->>'where' = 'cloud' order by q.created_at limit 1 for update skip locked)
  returning j.*;
$$;
revoke all on function public.studio_cloud_claim() from public, anon, authenticated;
grant execute on function public.studio_cloud_claim() to service_role;

create index if not exists studio_jobs_cloud_queue on public.studio_jobs (created_at) where status = 'queued' and (payload->>'where') = 'cloud';
