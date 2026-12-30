create or replace function public.save_my_profile(
  p_name text,
  p_birth_date date,
  p_age integer,
  p_gender text,
  p_avatar_url text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_name is null or char_length(btrim(p_name)) < 2 or char_length(btrim(p_name)) > 60 then
    raise exception 'Invalid profile name' using errcode = '22023';
  end if;
  if p_birth_date is null or p_birth_date > (current_date - interval '18 years')::date then
    raise exception 'User must be at least 18 years old' using errcode = '22023';
  end if;
  if p_age is null or p_age < 18 or p_age > 120 then
    raise exception 'Invalid age' using errcode = '22023';
  end if;
  if p_gender not in ('male', 'female') then
    raise exception 'Invalid gender' using errcode = '22023';
  end if;
  insert into public.profiles (id, name, birth_date, age, gender, avatar_url, updated_at)
  values (v_user_id, btrim(p_name), p_birth_date, p_age, p_gender, p_avatar_url, now())
  on conflict (id) do update set
    name = excluded.name, birth_date = excluded.birth_date, age = excluded.age,
    gender = excluded.gender, avatar_url = excluded.avatar_url, updated_at = now();
end;
$$;
revoke all on function public.save_my_profile(text, date, integer, text, text) from public, anon;
grant execute on function public.save_my_profile(text, date, integer, text, text) to authenticated;
