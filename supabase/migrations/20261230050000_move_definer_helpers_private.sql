create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.save_my_profile_impl(
  p_name text, p_birth_date date, p_age integer, p_gender text, p_avatar_url text default null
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
  insert into public.profiles(id,name,birth_date,age,gender,avatar_url,updated_at)
  values(v_user_id,btrim(p_name),p_birth_date,p_age,p_gender,p_avatar_url,now())
  on conflict(id) do update set name=excluded.name,birth_date=excluded.birth_date,age=excluded.age,
    gender=excluded.gender,avatar_url=excluded.avatar_url,updated_at=now();
end;
$$;
revoke all on function private.save_my_profile_impl(text,date,integer,text,text) from public, anon;
grant execute on function private.save_my_profile_impl(text,date,integer,text,text) to authenticated;
create or replace function public.save_my_profile(
  p_name text,p_birth_date date,p_age integer,p_gender text,p_avatar_url text default null
)
returns void language sql security invoker set search_path = ''
as $$ select private.save_my_profile_impl(p_name,p_birth_date,p_age,p_gender,p_avatar_url); $$;
revoke all on function public.save_my_profile(text,date,integer,text,text) from public, anon;
grant execute on function public.save_my_profile(text,date,integer,text,text) to authenticated;

create or replace function private.like_profile_impl(p_target_id uuid)
returns table(matched boolean, chat_id uuid)
language plpgsql security definer set search_path = ''
as $$
declare v_user_id uuid := auth.uid(); v_chat_id uuid;
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode = '28000'; end if;
  if p_target_id is null or p_target_id = v_user_id then raise exception 'Invalid target profile' using errcode = '22023'; end if;
  if not exists(select 1 from public.profiles p where p.id=p_target_id) then raise exception 'Profile not found' using errcode = 'P0002'; end if;
  if exists(select 1 from public.blocks b where (b.blocker_id=v_user_id and b.blocked_id=p_target_id) or (b.blocker_id=p_target_id and b.blocked_id=v_user_id)) then
    raise exception 'This profile is unavailable' using errcode = '42501';
  end if;
  insert into public.likes(actor_id,target_id) values(v_user_id,p_target_id) on conflict(actor_id,target_id) do nothing;
  if exists(select 1 from public.likes l where l.actor_id=p_target_id and l.target_id=v_user_id) then
    insert into public.chats(user1_id,user2_id) values(least(v_user_id,p_target_id),greatest(v_user_id,p_target_id))
    on conflict(user1_id,user2_id) do update set user1_id=excluded.user1_id returning id into v_chat_id;
    return query select true,v_chat_id;
  end if;
  return query select false,null::uuid;
end;
$$;
revoke all on function private.like_profile_impl(uuid) from public, anon;
grant execute on function private.like_profile_impl(uuid) to authenticated;
create or replace function public.like_profile(p_target_id uuid)
returns table(matched boolean,chat_id uuid)
language sql security invoker set search_path = ''
as $$ select * from private.like_profile_impl(p_target_id); $$;
revoke all on function public.like_profile(uuid) from public, anon;
grant execute on function public.like_profile(uuid) to authenticated;