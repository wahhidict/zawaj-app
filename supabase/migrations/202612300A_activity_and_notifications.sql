-- Mawadda activity, saved profiles, profile visits and in-app notifications.
-- Additive migration: preserves all existing users, chats, messages and likes.

create table if not exists public.favorites (
  user_id uuid not null references public.profiles(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, profile_id),
  constraint favorites_no_self check (user_id <> profile_id)
);
create index if not exists favorites_profile_id_idx on public.favorites(profile_id);

create table if not exists public.profile_visits (
  id uuid primary key default gen_random_uuid(),
  visitor_id uuid not null references public.profiles(id) on delete cascade,
  visited_id uuid not null references public.profiles(id) on delete cascade,
  visit_day date not null default current_date,
  created_at timestamptz not null default now(),
  constraint profile_visits_no_self check (visitor_id <> visited_id),
  constraint profile_visits_once_per_day unique (visitor_id, visited_id, visit_day)
);
create index if not exists profile_visits_visited_created_idx on public.profile_visits(visited_id, created_at desc);
create index if not exists profile_visits_visitor_created_idx on public.profile_visits(visitor_id, created_at desc);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  dedupe_key text not null,
  type text not null check (type in ('like', 'match', 'message', 'visit', 'system')),
  title text not null,
  body text not null,
  target_tab text not null default 'notifications',
  target_id uuid,
  is_read boolean not null default false,
  created_at timestamptz not null default now(),
  unique (user_id, dedupe_key)
);
create index if not exists notifications_user_created_idx on public.notifications(user_id, created_at desc);

alter table public.favorites enable row level security;
alter table public.profile_visits enable row level security;
alter table public.notifications enable row level security;

drop policy if exists "favorites_select_own" on public.favorites;
create policy "favorites_select_own" on public.favorites for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "favorites_insert_own" on public.favorites;
create policy "favorites_insert_own" on public.favorites for insert to authenticated with check (user_id = (select auth.uid()) and profile_id <> (select auth.uid()));
drop policy if exists "favorites_delete_own" on public.favorites;
create policy "favorites_delete_own" on public.favorites for delete to authenticated using (user_id = (select auth.uid()));

drop policy if exists "profile_visits_read_participants" on public.profile_visits;
create policy "profile_visits_read_participants" on public.profile_visits for select to authenticated using (visitor_id = (select auth.uid()) or visited_id = (select auth.uid()));
drop policy if exists "profile_visits_insert_self" on public.profile_visits;
create policy "profile_visits_insert_self" on public.profile_visits for insert to authenticated with check (visitor_id = (select auth.uid()) and visited_id <> (select auth.uid()));

drop policy if exists "notifications_read_own" on public.notifications;
create policy "notifications_read_own" on public.notifications for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "notifications_update_own" on public.notifications;
create policy "notifications_update_own" on public.notifications for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

grant select, insert, delete on public.favorites to authenticated;
grant select, insert on public.profile_visits to authenticated;
grant select on public.notifications to authenticated;
grant update (is_read) on public.notifications to authenticated;

create or replace function public.notify_mawadda_like()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_mutual boolean;
begin
  select exists (select 1 from public.likes l where l.actor_id = new.target_id and l.target_id = new.actor_id) into v_mutual;
  if v_mutual then
    insert into public.notifications(user_id, actor_id, dedupe_key, type, title, body, target_tab)
    values
      (new.actor_id, new.target_id, 'match:' || new.target_id::text, 'match', 'توافق متبادل!', 'يمكنكما بدء المحادثة الآن.', 'chats'),
      (new.target_id, new.actor_id, 'match:' || new.actor_id::text, 'match', 'توافق متبادل!', 'يمكنكما بدء المحادثة الآن.', 'chats')
    on conflict (user_id, dedupe_key) do nothing;
  else
    insert into public.notifications(user_id, actor_id, dedupe_key, type, title, body, target_tab)
    values (new.target_id, new.actor_id, 'like:' || new.actor_id::text, 'like', 'إعجاب جديد بملفك', 'أبدى شخص اهتماماً بالتعرّف عليك.', 'likes')
    on conflict (user_id, dedupe_key) do nothing;
  end if;
  return new;
end;
$$;

create or replace function public.notify_mawadda_message()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_recipient uuid; v_sender_name text;
begin
  select case when c.user1_id = new.sender_id then c.user2_id else c.user1_id end into v_recipient
  from public.chats c where c.id = new.chat_id and (c.user1_id = new.sender_id or c.user2_id = new.sender_id);
  if v_recipient is not null then
    select p.name into v_sender_name from public.profiles p where p.id = new.sender_id;
    insert into public.notifications(user_id, actor_id, dedupe_key, type, title, body, target_tab, target_id)
    values (v_recipient, new.sender_id, 'message:' || new.id::text, 'message', coalesce(v_sender_name, 'رسالة جديدة'), left(new.content, 180), 'chats', new.chat_id)
    on conflict (user_id, dedupe_key) do nothing;
  end if;
  return new;
end;
$$;

create or replace function public.notify_mawadda_profile_visit()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_visitor_name text;
begin
  select p.name into v_visitor_name from public.profiles p where p.id = new.visitor_id;
  insert into public.notifications(user_id, actor_id, dedupe_key, type, title, body, target_tab)
  values (new.visited_id, new.visitor_id, 'visit:' || new.visitor_id::text || ':' || new.visit_day::text, 'visit', coalesce(v_visitor_name, 'زائر جديد'), 'زار ملفك الشخصي.', 'activity')
  on conflict (user_id, dedupe_key) do nothing;
  return new;
end;
$$;

drop trigger if exists mawadda_notify_like on public.likes;
create trigger mawadda_notify_like after insert on public.likes for each row execute function public.notify_mawadda_like();
drop trigger if exists mawadda_notify_message on public.messages;
create trigger mawadda_notify_message after insert on public.messages for each row execute function public.notify_mawadda_message();
drop trigger if exists mawadda_notify_profile_visit on public.profile_visits;
create trigger mawadda_notify_profile_visit after insert on public.profile_visits for each row execute function public.notify_mawadda_profile_visit();

do $$
begin
  alter publication supabase_realtime add table public.notifications;
exception when duplicate_object then null;
end $$;
