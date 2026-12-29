-- Zawaj / Mawadda MVP database migration.
-- This is intentionally isolated in schema `zawaj` to avoid touching Wasel's public tables.

create schema if not exists zawaj;
grant usage on schema zawaj to authenticated, service_role;
alter role authenticator set pgrst.db_schemas = 'public, graphql_public, zawaj';
notify pgrst, 'reload config';
alter default privileges for role postgres in schema zawaj revoke all on tables from authenticated;
alter default privileges for role postgres in schema zawaj grant all on tables to service_role;

create table if not exists zawaj.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 60),
  birth_date date not null,
  age integer not null check (age between 18 and 120),
  gender text not null check (gender in ('male', 'female')),
  avatar_url text,
  created_at timestamptz not null default now(),
  constraint profiles_birth_date_adult check (birth_date <= (current_date - interval '18 years')::date)
);

create or replace function zawaj.set_profile_age()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.birth_date is null then raise exception 'birth_date is required'; end if;
  if new.birth_date > (current_date - interval '18 years')::date then
    raise exception 'Users must be at least 18 years old';
  end if;
  new.age := extract(year from age(current_date, new.birth_date))::integer;
  return new;
end;
$$;
drop trigger if exists trg_set_profile_age on zawaj.profiles;
create trigger trg_set_profile_age before insert or update of birth_date on zawaj.profiles
for each row execute function zawaj.set_profile_age();

create table if not exists zawaj.skipped_users (
  user_id uuid not null references zawaj.profiles(id) on delete cascade,
  skipped_user_id uuid not null references zawaj.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, skipped_user_id),
  constraint skipped_users_not_self check (user_id <> skipped_user_id)
);

create table if not exists zawaj.chats (
  id uuid primary key default gen_random_uuid(),
  user1_id uuid not null references zawaj.profiles(id) on delete cascade,
  user2_id uuid not null references zawaj.profiles(id) on delete cascade,
  last_message text,
  updated_at timestamptz not null default now(),
  constraint chats_distinct_users check (user1_id <> user2_id),
  constraint chats_canonical_user_order check (user1_id < user2_id),
  constraint chats_unique_pair unique (user1_id, user2_id)
);
create index if not exists chats_user1_updated_idx on zawaj.chats (user1_id, updated_at desc);
create index if not exists chats_user2_updated_idx on zawaj.chats (user2_id, updated_at desc);

create table if not exists zawaj.messages (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references zawaj.chats(id) on delete cascade,
  sender_id uuid not null references zawaj.profiles(id) on delete cascade,
  content text not null check (char_length(btrim(content)) between 1 and 5000),
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists messages_chat_created_idx on zawaj.messages (chat_id, created_at asc);

alter table zawaj.profiles enable row level security;
alter table zawaj.skipped_users enable row level security;
alter table zawaj.chats enable row level security;
alter table zawaj.messages enable row level security;

-- Profiles: full profile data (including date of birth) is private to its owner.
drop policy if exists profiles_select_own on zawaj.profiles;
create policy profiles_select_own on zawaj.profiles for select to authenticated using ((select auth.uid()) = id);
drop policy if exists profiles_insert_own on zawaj.profiles;
create policy profiles_insert_own on zawaj.profiles for insert to authenticated with check ((select auth.uid()) = id);
drop policy if exists profiles_update_own on zawaj.profiles;
create policy profiles_update_own on zawaj.profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
drop policy if exists profiles_delete_own on zawaj.profiles;
create policy profiles_delete_own on zawaj.profiles for delete to authenticated using ((select auth.uid()) = id);

-- Skipped users: users can only manage their own skip list.
drop policy if exists skipped_users_select_own on zawaj.skipped_users;
create policy skipped_users_select_own on zawaj.skipped_users for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists skipped_users_insert_own on zawaj.skipped_users;
create policy skipped_users_insert_own on zawaj.skipped_users for insert to authenticated
with check ((select auth.uid()) = user_id and skipped_user_id <> (select auth.uid()));
drop policy if exists skipped_users_delete_own on zawaj.skipped_users;
create policy skipped_users_delete_own on zawaj.skipped_users for delete to authenticated using ((select auth.uid()) = user_id);

-- Chats: only participants can read/create a chat; no client-side participant or preview mutation.
drop policy if exists chats_select_participant on zawaj.chats;
create policy chats_select_participant on zawaj.chats for select to authenticated
using ((select auth.uid()) = user1_id or (select auth.uid()) = user2_id);
drop policy if exists chats_insert_participant on zawaj.chats;
create policy chats_insert_participant on zawaj.chats for insert to authenticated
with check (((select auth.uid()) = user1_id or (select auth.uid()) = user2_id) and user1_id < user2_id);

-- Messages: access is inherited only from participant membership in the parent chat.
drop policy if exists messages_select_participant on zawaj.messages;
create policy messages_select_participant on zawaj.messages for select to authenticated using (
  exists (select 1 from zawaj.chats c where c.id = messages.chat_id
    and ((select auth.uid()) = c.user1_id or (select auth.uid()) = c.user2_id))
);
drop policy if exists messages_insert_participant on zawaj.messages;
create policy messages_insert_participant on zawaj.messages for insert to authenticated with check (
  sender_id = (select auth.uid()) and exists (
    select 1 from zawaj.chats c where c.id = messages.chat_id
      and ((select auth.uid()) = c.user1_id or (select auth.uid()) = c.user2_id))
);
drop policy if exists messages_update_recipient_read on zawaj.messages;
create policy messages_update_recipient_read on zawaj.messages for update to authenticated using (
  sender_id <> (select auth.uid()) and exists (
    select 1 from zawaj.chats c where c.id = messages.chat_id
      and ((select auth.uid()) = c.user1_id or (select auth.uid()) = c.user2_id))
) with check (
  is_read = true and sender_id <> (select auth.uid()) and exists (
    select 1 from zawaj.chats c where c.id = messages.chat_id
      and ((select auth.uid()) = c.user1_id or (select auth.uid()) = c.user2_id))
);

revoke all on all tables in schema zawaj from authenticated;
grant select, insert, update, delete on zawaj.profiles to authenticated;
grant select, insert, delete on zawaj.skipped_users to authenticated;
grant select, insert on zawaj.chats to authenticated;
grant select, insert on zawaj.messages to authenticated;
grant update (is_read) on zawaj.messages to authenticated;

-- This view exposes only discovery-safe fields; birth_date remains private.
create or replace view zawaj.discovery_profiles with (security_barrier = true) as
select id, name, extract(year from age(current_date, birth_date))::integer as age, gender, avatar_url, created_at
from zawaj.profiles where id <> (select auth.uid());
revoke all on zawaj.discovery_profiles from public, anon;
grant select on zawaj.discovery_profiles to authenticated;

-- Update the chat preview in a trigger; clients cannot write the preview themselves.
create or replace function zawaj.update_chat_preview()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update zawaj.chats set last_message = left(new.content, 250), updated_at = new.created_at where id = new.chat_id;
  return new;
end;
$$;
revoke all on function zawaj.set_profile_age() from public, anon, authenticated;
revoke all on function zawaj.update_chat_preview() from public, anon, authenticated;
drop trigger if exists trg_update_chat_preview on zawaj.messages;
create trigger trg_update_chat_preview after insert on zawaj.messages
for each row execute function zawaj.update_chat_preview();

-- Public read access is intentional for profile photos; write/list/delete are folder-scoped to the owner.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = excluded.public, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists zawaj_avatars_upload_own_folder on storage.objects;
create policy zawaj_avatars_upload_own_folder on storage.objects for insert to authenticated
with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists zawaj_avatars_list_own_folder on storage.objects;
create policy zawaj_avatars_list_own_folder on storage.objects for select to authenticated
using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists zawaj_avatars_update_own_folder on storage.objects;
create policy zawaj_avatars_update_own_folder on storage.objects for update to authenticated
using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text)
with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists zawaj_avatars_delete_own_folder on storage.objects;
create policy zawaj_avatars_delete_own_folder on storage.objects for delete to authenticated
using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='zawaj' and tablename='messages') then
    alter publication supabase_realtime add table zawaj.messages;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='zawaj' and tablename='chats') then
    alter publication supabase_realtime add table zawaj.chats;
  end if;
end $$;

-- Keep the stored age column synchronized after birthdays; the discovery view also computes age live.
do $$ begin
  if not exists (select 1 from cron.job where jobname = 'zawaj-refresh-profile-ages') then
    perform cron.schedule(
      'zawaj-refresh-profile-ages',
      '5 0 * * *',
      $job$
        update zawaj.profiles
        set age = extract(year from age(current_date, birth_date))::integer
        where age <> extract(year from age(current_date, birth_date))::integer;
      $job$
    );
  end if;
end $$;
