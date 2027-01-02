-- Customer credential update Edge Function updates all linked business profiles.
-- Keep the grant limited to the service role; public clients remain governed by RLS.
grant select, update on table public.sajilohub_customer_profiles to service_role;
