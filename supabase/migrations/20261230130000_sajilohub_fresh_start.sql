create or replace function public.sajilohub_reset_org_data(p_org_id text, p_owner_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
 if v_uid is null or v_uid <> p_owner_id then raise exception 'Only the signed-in organization owner can reset this business'; end if;
 if not exists (select 1 from public.sajilohub_organizations where id=p_org_id and owner_id=p_owner_id) then raise exception 'Business not found for this owner'; end if;
 delete from public.sajilohub_attendance_records where organization_id=p_org_id;
 delete from public.sajilohub_attendance_qr_sessions where organization_id=p_org_id;
 delete from public.apna_share_messages where organization_id=p_org_id;
 delete from public.apna_share_member_update_requests where organization_id=p_org_id;
 delete from public.apna_share_unit_transfers where organization_id=p_org_id;
 delete from public.apna_share_transfer_requests where organization_id=p_org_id;
 delete from public.apna_share_unit_allotments where organization_id=p_org_id;
 delete from public.apna_share_sell_offers where organization_id=p_org_id;
 delete from public.apna_share_member_accounts where organization_id=p_org_id;
 delete from public.apna_share_ledger where organization_id=p_org_id;
 delete from public.apna_share_business_updates where organization_id=p_org_id;
 delete from public.apna_share_daily_valuations where organization_id=p_org_id;
 delete from public.apna_share_payment_settings where organization_id=p_org_id;
 delete from public.apna_share_members where organization_id=p_org_id;
 delete from public.sajilohub_user_accounts where organization_id=p_org_id;
 update public.sajilohub_organizations set name='My Business',business_type='Business',logo=null,dashboard_config='{}'::jsonb,updated_at=now() where id=p_org_id and owner_id=p_owner_id;
 return jsonb_build_object('ok',true,'organization_id',p_org_id,'reset_at',now());
end; $$;
revoke all on function public.sajilohub_reset_org_data(text,uuid) from public,anon;
grant execute on function public.sajilohub_reset_org_data(text,uuid) to authenticated;
