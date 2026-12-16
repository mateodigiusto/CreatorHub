-- Referral mode per account: 'save' (a discount on their own plan, the default) or 'earn' (a share of what the people they bring pay).
alter table public.studio_invites add column if not exists ref_mode text;
