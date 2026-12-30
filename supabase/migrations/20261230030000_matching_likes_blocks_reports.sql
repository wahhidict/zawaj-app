-- Mawadda matching and safety foundation. Apply only to the dedicated Mawadda project.
create table if not exists public.likes (
  actor_id uuid not null references public.profiles(id) on delete cascade,
  target_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (actor_id, target_id),
  check (actor_id <> target_id)
);
create index if not exists likes_target_created_idx on public.likes(target_id, created_at desc);
create table if not exists public.blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index if not exists blocks_blocked_id_idx on public.blocks(blocked_id);
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reported_id uuid not null references public.profiles(id) on delete cascade,
  category text not null check (category in ('fake_profile','harassment','scam','inappropriate_content','underage','other')),
  details text check (details is null or char_length(details) <= 2000),
  status text not null default 'pending' check (status in ('pending','reviewing','resolved','dismissed')),
  created_at timestamptz not null default now(),
  check (reporter_id <> reported_id)
);
create index if not exists reports_status_created_idx on public.reports(status, created_at desc);
alter table public.likes enable row level security;
alter table public.blocks enable row level security;
alter table public.reports enable row level security;
drop policy if exists "likes visible to participants" on public.likes;
create policy "likes visible to participants" on public.likes for select to authenticated using (actor_id = (select auth.uid()) or target_id = (select auth.uid()));
drop policy if exists "likes create own" on public.likes;
create policy "likes create own" on public.likes for insert to authenticated with check (actor_id = (select auth.uid()));
drop policy if exists "blocks visible to participants" on public.blocks;
create policy "blocks visible to participants" on public.blocks for select to authenticated using (blocker_id = (select auth.uid()) or blocked_id = (select auth.uid()));
drop policy if exists "blocks create own" on public.blocks;
create policy "blocks create own" on public.blocks for insert to authenticated with check (blocker_id = (select auth.uid()));
drop policy if exists "blocks remove own" on public.blocks;
create policy "blocks remove own" on public.blocks for delete to authenticated using (blocker_id = (select auth.uid()));
drop policy if exists "reports create own" on public.reports;
create policy "reports create own" on public.reports for insert to authenticated with check (reporter_id = (select auth.uid()));
drop policy if exists "reports read own" on public.reports;
create policy "reports read own" on public.reports for select to authenticated using (reporter_id = (select auth.uid()));
revoke all on public.likes, public.blocks, public.reports from anon, authenticated;
grant select, insert (actor_id,target_id) on public.likes to authenticated;
grant select, insert (blocker_id,blocked_id), delete on public.blocks to authenticated;
grant insert (reporter_id,reported_id,category,details), select on public.reports to authenticated;
revoke insert on public.chats from authenticated;
create or replace function public.like_profile(p_target_id uuid)
returns table(matched boolean, chat_id uuid)
language plpgsql security definer set search_path = ''
as $$
declare v_user_id uuid := auth.uid(); v_chat_id uuid;
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode = '28000'; end if;
  if p_target_id is null or p_target_id = v_user_id then raise exception 'Invalid target profile' using errcode = '22023'; end if;
  if not exists (select 1 from public.profiles p where p.id = p_target_id) then raise exception 'Profile not found' using errcode = 'P0002'; end if;
  if exists (select 1 from public.blocks b where (b.blocker_id = v_user_id and b.blocked_id = p_target_id) or (b.blocker_id = p_target_id and b.blocked_id = v_user_id)) then
    raise exception 'This profile is unavailable' using errcode = '42501';
  end if;
  insert into public.likes(actor_id,target_id) values(v_user_id,p_target_id) on conflict(actor_id,target_id) do nothing;
  if exists (select 1 from public.likes l where l.actor_id = p_target_id and l.target_id = v_user_id) then
    insert into public.chats(user1_id,user2_id) values(least(v_user_id,p_target_id), greatest(v_user_id,p_target_id))
    on conflict(user1_id,user2_id) do update set user1_id = excluded.user1_id returning id into v_chat_id;
    return query select true, v_chat_id;
  end if;
  return query select false, null::uuid;
end;
$$;
revoke all on function public.like_profile(uuid) from public, anon;
grant execute on function public.like_profile(uuid) to authenticated;
drop policy if exists "chats read participants" on public.chats;
create policy "chats read participants" on public.chats for select to authenticated using (
 (user1_id = (select auth.uid()) or user2_id = (select auth.uid()))
 and not exists (select 1 from public.blocks b where (b.blocker_id = user1_id and b.blocked_id = user2_id) or (b.blocker_id = user2_id and b.blocked_id = user1_id))
);
drop policy if exists "messages read participants" on public.messages;
create policy "messages read participants" on public.messages for select to authenticated using (
 exists (select 1 from public.chats c where c.id = chat_id and (c.user1_id = (select auth.uid()) or c.user2_id = (select auth.uid()))
 and not exists (select 1 from public.blocks b where (b.blocker_id = c.user1_id and b.blocked_id = c.user2_id) or (b.blocker_id = c.user2_id and b.blocked_id = c.user1_id)))
);
drop policy if exists "messages send as self" on public.messages;
create policy "messages send as self" on public.messages for insert to authenticated with check (
 sender_id = (select auth.uid()) and exists (select 1 from public.chats c where c.id = chat_id and (c.user1_id = (select auth.uid()) or c.user2_id = (select auth.uid()))
 and not exists (select 1 from public.blocks b where (b.blocker_id = c.user1_id and b.blocked_id = c.user2_id) or (b.blocker_id = c.user2_id and b.blocked_id = c.user1_id)))
);
drop policy if exists "recipient marks messages read" on public.messages;
create policy "recipient marks messages read" on public.messages for update to authenticated using (
 sender_id <> (select auth.uid()) and exists (select 1 from public.chats c where c.id = chat_id and (c.user1_id = (select auth.uid()) or c.user2_id = (select auth.uid()))
 and not exists (select 1 from public.blocks b where (b.blocker_id = c.user1_id and b.blocked_id = c.user2_id) or (b.blocker_id = c.user2_id and b.blocked_id = c.user1_id)))
) with check (
 is_read = true and sender_id <> (select auth.uid()) and exists (select 1 from public.chats c where c.id = chat_id and (c.user1_id = (select auth.uid()) or c.user2_id = (select auth.uid()))
 and not exists (select 1 from public.blocks b where (b.blocker_id = c.user1_id and b.blocked_id = c.user2_id) or (b.blocker_id = c.user2_id and b.blocked_id = c.user1_id)))
);
