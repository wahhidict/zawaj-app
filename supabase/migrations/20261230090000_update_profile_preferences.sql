create or replace function private.update_my_profile_details_impl(
  p_city text, p_education text, p_marital_status text
)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user_id uuid := auth.uid();
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode = '28000'; end if;
  if p_city not in ('دمشق','ريف دمشق','حلب','حمص','حماة','اللاذقية','طرطوس','إدلب','درعا','السويداء','دير الزور','الرقة','الحسكة','القنيطرة','خارج سوريا') then raise exception 'Invalid city' using errcode = '22023'; end if;
  if p_education not in ('غير محدد','ثانوية','معهد','دبلوم','بكالوريوس','ماجستير','دكتوراه','أخرى') then raise exception 'Invalid education' using errcode = '22023'; end if;
  if p_marital_status not in ('غير محدد','أعزب','متزوج','مطلق','أرمل') then raise exception 'Invalid marital status' using errcode = '22023'; end if;
  update public.profiles set city=p_city,education=p_education,marital_status=p_marital_status,updated_at=now()
  where id=v_user_id;
  if not found then raise exception 'Profile not found' using errcode = 'P0002'; end if;
end;
$$;
revoke all on function private.update_my_profile_details_impl(text,text,text) from public, anon;
grant execute on function private.update_my_profile_details_impl(text,text,text) to authenticated;

create or replace function public.update_my_profile_details(p_city text,p_education text,p_marital_status text)
returns void language sql security invoker set search_path = ''
as $$ select private.update_my_profile_details_impl(p_city,p_education,p_marital_status); $$;
revoke all on function public.update_my_profile_details(text,text,text) from public, anon;
grant execute on function public.update_my_profile_details(text,text,text) to authenticated;
