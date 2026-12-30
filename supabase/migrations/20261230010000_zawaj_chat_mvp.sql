-- Mawadda standalone Supabase schema.
-- Apply only to the dedicated Mawadda project (ysyfbbzktxzbhhfmfker).
-- This migration must never be applied to Wasel's Supabase project.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 60),
  birth_date date not null check (birth_date <= (current_date - interval '18 years')::date),
  age integer not null check (age between 18 and 120),
  gender text not null check (gender in ('male','female')),
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists profiles_discovery_idx on public.profiles(gender, created_at desc);

create or replace function public.set_profile_age()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.birth_date is null or new.birth_date > (current_date - interval '18 years')::date then
    raise exception 'Users must be at least 18 years old';
  end if;
  new.age := extract(year from age(current_date, new.birth_date))::integer;
  new.updated_at := now();
  return new;
end;
$$;
drop trigger if exists trg_set_profile_age on public.profiles;
create trigger trg_set_profile_age before insert or update of birth_date on public.profiles
for each row execute function public.set_profile_age();

create table if not exists public.skipped_users (
  user_id uuid not null references public.profiles(id) on delete cascade,
  skipped_user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, skipped_user_id),
  check (user_id <> skipped_user_id)
);
create index if not exists skipped_users_skipped_user_id_idx on public.skipped_users(skipped_user_id);

create table if not exists public.chats (
  id uuid primary key default gen_random_uuid(),
  user1_id uuid not null references public.profiles(id) on delete cascade,
  user2_id uuid not null references public.profiles(id) on delete cascade,
  last_message text,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  check (user1_id < user2_id),
  unique (user1_id, user2_id)
);
create index if not exists chats_user1_updated_idx on public.chats(user1_id, updated_at desc);
create index if not exists chats_user2_updated_idx on public.chats(user2_id, updated_at desc);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references public.chats(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  content text not null check (char_length(btrim(content)) between 1 and 5000),
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists messages_chat_created_idx on public.messages(chat_id, created_at asc);
create index if not exists messages_sender_id_idx on public.messages(sender_id);
create index if not exists messages_unread_idx on public.messages(chat_id, is_read) where is_read = false;

create or replace function public.update_chat_preview()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.chats set last_message = left(new.content, 250), updated_at = new.created_at
  where id = new.chat_id;
  return new;
end;
$$;
drop trigger if exists trg_update_chat_preview on public.messages;
create trigger trg_update_chat_preview after insert on public.messages
for each row execute function public.update_chat_preview();

alter table public.profiles enable row level security;
alter table public.skipped_users enable row level security;
alter table public.chats enable row level security;
alter table public.messages enable row level security;

drop policy if exists "profiles authenticated read public fields" on public.profiles;
create policy "profiles authenticated read public fields" on public.profiles
for select to authenticated using (true);
drop policy if exists "profiles insert own" on public.profiles;
create policy "profiles insert own" on public.profiles
for insert to authenticated with check (id = (select auth.uid()));
drop policy if exists "profiles update own" on public.profiles;
create policy "profiles update own" on public.profiles
for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

drop policy if exists "skips read own" on public.skipped_users;
create policy "skips read own" on public.skipped_users
for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "skips insert own" on public.skipped_users;
create policy "skips insert own" on public.skipped_users
for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists "skips delete own" on public.skipped_users;
create policy "skips delete own" on public.skipped_users
for delete to authenticated using (user_id = (select auth.uid()));

drop policy if exists "chats read participants" on public.chats;
create policy "chats read participants" on public.chats
for select to authenticated using (user1_id = (select auth.uid()) or user2_id = (select auth.uid()));
drop policy if exists "chats create participants" on public.chats;
create policy "chats create participants" on public.chats
for insert to authenticated with check (
  (user1_id = (select auth.uid()) or user2_id = (select auth.uid())) and user1_id < user2_id
);

drop policy if exists "messages read participants" on public.messages;
create policy "messages read participants" on public.messages
for select to authenticated using (
  exists (select 1 from public.chats c where c.id = chat_id
    and (c.user1_id = (select auth.uid()) or c.user2_id = (select auth.uid())))
);
drop policy if exists "messages send as self" on public.messages;
create policy "messages send as self" on public.messages
for insert to authenticated with check (
  sender_id = (select auth.uid()) and exists (
    select 1 from public.chats c where c.id = chat_id
      and (c.user1_id = (select auth.uid()) or c.user2_id = (select auth.uid())))
);
drop policy if exists "recipient marks messages read" on public.messages;
create policy "recipient marks messages read" on public.messages
for update to authenticated using (
  sender_id <> (select auth.uid()) and exists (
    select 1 from public.chats c where c.id = chat_id
      and (c.user1_id = (select auth.uid()) or c.user2_id = (select auth.uid())))
) with check (
  is_read = true and sender_id <> (select auth.uid()) and exists (
    select 1 from public.chats c where c.id = chat_id
      and (c.user1_id = (select auth.uid()) or c.user2_id = (select auth.uid())))
);

-- Remove broad default Supabase grants; RLS is an additional row-level guard, not a substitute for least privilege.
revoke all on public.profiles, public.skipped_users, public.chats, public.messages from anon, authenticated;

grant select (id,name,age,gender,avatar_url,created_at,updated_at) on public.profiles to authenticated;
grant insert (id,name,birth_date,age,gender,avatar_url) on public.profiles to authenticated;
grant update (name,birth_date,age,gender,avatar_url) on public.profiles to authenticated;
-- PostgREST upsert requires table-level INSERT and UPDATE; RLS still limits writes to the caller's own profile.
grant insert, update on table public.profiles to authenticated;

grant select, insert (user_id,skipped_user_id), delete on public.skipped_users to authenticated;
grant select on public.chats to authenticated;
grant insert (user1_id,user2_id) on public.chats to authenticated;
grant select on public.messages to authenticated;
grant insert (chat_id,sender_id,content) on public.messages to authenticated;
grant update (is_read) on public.messages to authenticated;

create or replace view public.discovery_profiles
with (security_invoker = true, security_barrier = true) as
select id,name,age,gender,avatar_url,created_at from public.profiles;
revoke all on public.discovery_profiles from anon, authenticated;
grant select on public.discovery_profiles to authenticated;

revoke all on function public.set_profile_age() from public, anon, authenticated;
revoke all on function public.update_chat_preview() from public, anon, authenticated;
grant execute on function public.update_chat_preview() to service_role;

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('avatars','avatars',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=true,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];

drop policy if exists "avatar images public read" on storage.objects;
create policy "avatar images public read" on storage.objects
for select to public using (bucket_id='avatars');
drop policy if exists "users upload own avatar" on storage.objects;
create policy "users upload own avatar" on storage.objects
for insert to authenticated with check (bucket_id='avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);
drop policy if exists "users update own avatar" on storage.objects;
create policy "users update own avatar" on storage.objects
for update to authenticated using (bucket_id='avatars' and (storage.foldername(name))[1]=(select auth.uid())::text)
with check (bucket_id='avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);
drop policy if exists "users delete own avatar" on storage.objects;
create policy "users delete own avatar" on storage.objects
for delete to authenticated using (bucket_id='avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='chats') then
    alter publication supabase_realtime add table public.chats;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='messages') then
    alter publication supabase_realtime add table public.messages;
  end if;
end $$;
