revoke insert, update on table public.profiles from authenticated;
revoke insert (id,name,birth_date,age,gender,avatar_url) on table public.profiles from authenticated;
revoke update (name,birth_date,age,gender,avatar_url) on table public.profiles from authenticated;