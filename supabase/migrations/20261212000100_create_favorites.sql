begin;

create table public.favorites (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  item_key text not null check (
    item_key ~ '^(motif|outfit|outfit-bottom):[a-zA-Z0-9_-]{1,100}$'
  ),
  created_at timestamptz not null default now(),
  primary key (user_id, item_key)
);

alter table public.favorites enable row level security;
revoke all on public.favorites from public, anon, authenticated;
grant select, delete on public.favorites to authenticated;
grant insert (user_id, item_key) on public.favorites to authenticated;

create policy favorites_read_own on public.favorites
  for select to authenticated using (user_id = (select auth.uid()));
create policy favorites_add_own on public.favorites
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy favorites_delete_own on public.favorites
  for delete to authenticated using (user_id = (select auth.uid()));

notify pgrst, 'reload schema';
commit;
