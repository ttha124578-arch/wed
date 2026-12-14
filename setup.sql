-- รันครั้งเดียวใน Supabase > SQL Editor
create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null default 'สมาชิก',
  is_admin boolean not null default false
);
create table public.docs (
  collection text not null,
  id text not null,
  owner uuid not null default auth.uid() references auth.users on delete cascade,
  data jsonb not null default '{}',
  primary key (collection, id)
);
alter table public.profiles enable row level security;
alter table public.docs enable row level security;

create function public.new_profile() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, name)
  values (new.id, coalesce(nullif(left(new.raw_user_meta_data->>'name', 40), ''), 'สมาชิก'));
  return new;
end $$;
create trigger on_new_user after insert on auth.users for each row execute function public.new_profile();

create function public.is_admin() returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select is_admin from public.profiles where id = auth.uid()), false)
$$;

create policy "read names" on public.profiles for select to authenticated using (true);

create policy "read" on public.docs for select to authenticated
  using (collection in ('posts','replies') or owner = auth.uid());
create policy "insert own" on public.docs for insert to authenticated
  with check (owner = auth.uid() and (
    (collection in ('posts','replies') and id = auth.uid()::text)
    or collection = 'data/users/' || auth.uid()::text));
create policy "update" on public.docs for update to authenticated
  using (owner = auth.uid() or (public.is_admin() and collection in ('posts','replies')))
  with check (
    (collection in ('posts','replies') and id = owner::text and (owner = auth.uid() or public.is_admin()))
    or (owner = auth.uid() and collection = 'data/users/' || auth.uid()::text));
create policy "delete own" on public.docs for delete to authenticated using (owner = auth.uid());

-- ตั้งผู้ดูแล (หลังสมัครแล้ว):
-- update public.profiles set is_admin = true where id = (select id from auth.users where email = 'you@example.com');
