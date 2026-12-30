-- Realtime delivery for incoming likes and block-state changes in Mawadda only.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public' and tablename='likes'
  ) then
    alter publication supabase_realtime add table public.likes;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public' and tablename='blocks'
  ) then
    alter publication supabase_realtime add table public.blocks;
  end if;
end $$;
