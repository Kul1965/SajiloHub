-- Allow a signed-in customer to read and maintain only their own profile.
grant select, insert, update on public.sajilohub_customer_profiles to authenticated;

drop policy if exists sajilohub_customer_profile_self_insert on public.sajilohub_customer_profiles;
create policy sajilohub_customer_profile_self_insert
on public.sajilohub_customer_profiles
for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists sajilohub_customer_profile_self_update on public.sajilohub_customer_profiles;
create policy sajilohub_customer_profile_self_update
on public.sajilohub_customer_profiles
for update to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());
