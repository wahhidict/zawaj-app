-- Add structured profile details and photo privacy preference for Mawadda.
-- Apply only to the dedicated Mawadda project (ysyfbbzktxzbhhfmfker).

alter table public.profiles
  add column if not exists city text not null default 'دمشق',
  add column if not exists education text not null default 'غير محدد',
  add column if not exists marital_status text not null default 'غير محدد',
  add column if not exists photo_blurred boolean not null default true;

alter table public.profiles
  drop constraint if exists profiles_city_check,
  add constraint profiles_city_check check (city = any (array[
    'دمشق','ريف دمشق','حلب','حمص','حماة','اللاذقية','طرطوس','إدلب',
    'درعا','السويداء','دير الزور','الرقة','الحسكة','القنيطرة','خارج سوريا'
  ])),
  drop constraint if exists profiles_education_check,
  add constraint profiles_education_check check (education = any (array[
    'غير محدد','ثانوية','معهد','دبلوم','بكالوريوس','ماجستير','دكتوراه','أخرى'
  ])),
  drop constraint if exists profiles_marital_status_check,
  add constraint profiles_marital_status_check check (marital_status = any (array[
    'غير محدد','أعزب','متزوج','مطلق','أرمل'
  ]));

create index if not exists profiles_discovery_city_idx on public.profiles(city);
create index if not exists profiles_discovery_education_idx on public.profiles(education);
create index if not exists profiles_discovery_marital_idx on public.profiles(marital_status);

create or replace view public.discovery_profiles
with (security_invoker = true, security_barrier = true) as
select id,name,age,gender,avatar_url,city,education,marital_status,photo_blurred,created_at
from public.profiles;

grant select (city,education,marital_status,photo_blurred) on public.profiles to authenticated;
revoke all on public.discovery_profiles from anon, authenticated;
grant select on public.discovery_profiles to authenticated;

drop function if exists public.save_my_profile(text,date,integer,text,text);
drop function if exists private.save_my_profile_impl(text,date,integer,text,text);

create function private.save_my_profile_impl(
  p_name text,
  p_birth_date date,
  p_age integer,
  p_gender text,
  p_avatar_url text default null,
  p_city text default 'دمشق',
  p_education text default 'غير محدد',
  p_marital_status text default 'غير محدد',
  p_photo_blurred boolean default true
)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user_id uuid := auth.uid();
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode = '28000'; end if;
  if p_name is null or char_length(btrim(p_name)) < 2 or char_length(btrim(p_name)) > 60 then
    raise exception 'Invalid profile name' using errcode = '22023';
  end if;
  if p_birth_date is null or p_birth_date > (current_date - interval '18 years')::date then
    raise exception 'User must be at least 18 years old' using errcode = '22023';
  end if;
  if p_age is null or p_age < 18 or p_age > 120 then raise exception 'Invalid age' using errcode = '22023'; end if;
  if p_gender not in ('male','female') then raise exception 'Invalid gender' using errcode = '22023'; end if;
  if p_city not in ('دمشق','ريف دمشق','حلب','حمص','حماة','اللاذقية','طرطوس','إدلب','درعا','السويداء','دير الزور','الرقة','الحسكة','القنيطرة','خارج سوريا') then
    raise exception 'Invalid city' using errcode = '22023';
  end if;
  if p_education not in ('غير محدد','ثانوية','معهد','دبلوم','بكالوريوس','ماجستير','دكتوراه','أخرى') then
    raise exception 'Invalid education' using errcode = '22023';
  end if;
  if p_marital_status not in ('غير محدد','أعزب','متزوج','مطلق','أرمل') then
    raise exception 'Invalid marital status' using errcode = '22023';
  end if;
  insert into public.profiles(id,name,birth_date,age,gender,avatar_url,city,education,marital_status,photo_blurred,updated_at)
  values(v_user_id,btrim(p_name),p_birth_date,p_age,p_gender,p_avatar_url,p_city,p_education,p_marital_status,coalesce(p_photo_blurred,true),now())
  on conflict(id) do update set
    name=excluded.name,birth_date=excluded.birth_date,age=excluded.age,gender=excluded.gender,
    avatar_url=coalesce(excluded.avatar_url,public.profiles.avatar_url),
    city=excluded.city,education=excluded.education,marital_status=excluded.marital_status,
    photo_blurred=excluded.photo_blurred,updated_at=now();
end;
$$;
revoke all on function private.save_my_profile_impl(text,date,integer,text,text,text,text,text,boolean) from public, anon;
grant execute on function private.save_my_profile_impl(text,date,integer,text,text,text,text,text,boolean) to authenticated;

create function public.save_my_profile(
  p_name text,
  p_birth_date date,
  p_age integer,
  p_gender text,
  p_avatar_url text default null,
  p_city text default 'دمشق',
  p_education text default 'غير محدد',
  p_marital_status text default 'غير محدد',
  p_photo_blurred boolean default true
)
returns void language sql security invoker set search_path = ''
as $$
  select private.save_my_profile_impl(p_name,p_birth_date,p_age,p_gender,p_avatar_url,p_city,p_education,p_marital_status,p_photo_blurred);
$$;
revoke all on function public.save_my_profile(text,date,integer,text,text,text,text,text,boolean) from public, anon;
grant execute on function public.save_my_profile(text,date,integer,text,text,text,text,text,boolean) to authenticated;

create or replace function private.set_my_photo_blurred_impl(p_blurred boolean)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user_id uuid := auth.uid();
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode = '28000'; end if;
  update public.profiles set photo_blurred = coalesce(p_blurred,true), updated_at = now()
  where id = v_user_id;
  if not found then raise exception 'Profile not found' using errcode = 'P0002'; end if;
end;
$$;
revoke all on function private.set_my_photo_blurred_impl(boolean) from public, anon;
grant execute on function private.set_my_photo_blurred_impl(boolean) to authenticated;

create or replace function public.set_my_photo_blurred(p_blurred boolean)
returns void language sql security invoker set search_path = ''
as $$ select private.set_my_photo_blurred_impl(p_blurred); $$;
revoke all on function public.set_my_photo_blurred(boolean) from public, anon;
grant execute on function public.set_my_photo_blurred(boolean) to authenticated;
