-- Allow one shared customer auth user to hold a separate share account in each business.
-- Existing share members, ledger rows, and unit allotments are not modified.
alter table public.apna_share_member_accounts
 drop constraint if exists apna_share_member_accounts_auth_user_id_key;
alter table public.apna_share_member_accounts
 drop constraint if exists apna_share_member_accounts_username_key;
create unique index if not exists apna_share_member_accounts_org_auth_user_uidx
 on public.apna_share_member_accounts(organization_id,auth_user_id)
 where auth_user_id is not null;
-- The existing (organization_id, username) unique constraint remains in place.
