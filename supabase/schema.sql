-- =====================================================================
--  Karty klientek — baza danych (Supabase / PostgreSQL)
--  Uruchom całość raz: Supabase → SQL Editor → New query → Wklej → Run
--
--  Zasady dostępu:
--   • każda stylistka (salon) widzi i zmienia WYŁĄCZNIE dane swojego salonu,
--   • założyciel (tabela admins) widzi wszystkie salony i nimi zarządza,
--   • salon zablokowany lub z wygasłym abonamentem ma dane tylko do odczytu,
--   • nowe salony powstają tylko z kodu zaproszenia od założyciela.
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- ---------- tabele ----------
create table if not exists public.salons (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  owner       uuid not null references auth.users(id) on delete cascade,
  owner_email text,
  active      boolean not null default true,
  paid_until  date,
  created_at  timestamptz not null default now()
);

create table if not exists public.members (
  user_id  uuid not null references auth.users(id) on delete cascade,
  salon_id uuid not null references public.salons(id) on delete cascade,
  role     text not null default 'owner',
  email    text,
  primary key (user_id, salon_id)
);

create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);

create table if not exists public.invites (
  code       text primary key,
  note       text,
  created_at timestamptz not null default now(),
  used_by    uuid references auth.users(id) on delete set null,
  used_at    timestamptz,
  salon_id   uuid references public.salons(id) on delete set null
);

-- Wszystkie dane salonu (klientki, ankiety, wizyty, ustawienia) jako dokumenty JSON.
create table if not exists public.records (
  salon_id   uuid not null references public.salons(id) on delete cascade,
  kind       text not null check (kind in ('clients','surveys','appts','settings')),
  id         text not null,
  parent     text,
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (salon_id, kind, id)
);
create index if not exists records_salon_idx on public.records (salon_id, kind);

-- ---------- funkcje pomocnicze ----------
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

create or replace function public.is_member(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members where user_id = auth.uid() and salon_id = s);
$$;

create or replace function public.salon_writable(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.salons
                 where id = s and active and (paid_until is null or paid_until >= current_date));
$$;

-- znacznik czasu przy każdej zmianie
create or replace function public.touch() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;
drop trigger if exists records_touch on public.records;
create trigger records_touch before insert or update on public.records
  for each row execute function public.touch();

-- ---------- uprawnienia (jawnie, niezależnie od ustawień „Data API”) ----------
grant usage on schema public to authenticated;
revoke all on public.records, public.salons, public.members, public.admins, public.invites from anon;
grant select, insert, update, delete on public.records to authenticated;
grant select on public.salons, public.members, public.admins, public.invites to authenticated;

-- ---------- zabezpieczenia wierszy (RLS) ----------
alter table public.salons  enable row level security;
alter table public.members enable row level security;
alter table public.admins  enable row level security;
alter table public.invites enable row level security;
alter table public.records enable row level security;

drop policy if exists salons_read on public.salons;
create policy salons_read on public.salons for select
  using (public.is_member(id) or public.is_admin());

-- stylistka może zmienić tylko nazwę swojego salonu
revoke update on public.salons from authenticated, anon;
grant update (name) on public.salons to authenticated;
drop policy if exists salons_rename on public.salons;
create policy salons_rename on public.salons for update
  using (public.is_member(id)) with check (public.is_member(id));

drop policy if exists members_read on public.members;
create policy members_read on public.members for select
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists admins_read on public.admins;
create policy admins_read on public.admins for select
  using (user_id = auth.uid());

drop policy if exists invites_admin on public.invites;
create policy invites_admin on public.invites for select
  using (public.is_admin());

drop policy if exists records_read on public.records;
create policy records_read on public.records for select
  using (public.is_member(salon_id) or public.is_admin());

drop policy if exists records_insert on public.records;
create policy records_insert on public.records for insert
  with check (public.is_admin() or (public.is_member(salon_id) and public.salon_writable(salon_id)));

drop policy if exists records_update on public.records;
create policy records_update on public.records for update
  using (public.is_admin() or (public.is_member(salon_id) and public.salon_writable(salon_id)))
  with check (public.is_admin() or (public.is_member(salon_id) and public.salon_writable(salon_id)));

drop policy if exists records_delete on public.records;
create policy records_delete on public.records for delete
  using (public.is_admin() or (public.is_member(salon_id) and public.salon_writable(salon_id)));

-- ---------- funkcje wywoływane z aplikacji ----------

-- stylistka: załóż salon z kodu zaproszenia
create or replace function public.redeem_invite(p_code text, p_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); inv public.invites; sid uuid; mail text;
begin
  if uid is null then raise exception 'Zaloguj się, aby użyć kodu.'; end if;
  if coalesce(trim(p_name),'') = '' then raise exception 'Podaj nazwę salonu.'; end if;
  select * into inv from public.invites where code = upper(trim(p_code)) and used_by is null for update;
  if not found then raise exception 'Kod jest nieprawidłowy albo został już wykorzystany.'; end if;
  select email into mail from auth.users where id = uid;
  insert into public.salons (name, owner, owner_email) values (trim(p_name), uid, mail) returning id into sid;
  insert into public.members (user_id, salon_id, role, email) values (uid, sid, 'owner', mail);
  update public.invites set used_by = uid, used_at = now(), salon_id = sid where code = inv.code;
  return sid;
end $$;

-- założyciel: nowy kod zaproszenia
create or replace function public.admin_create_invite(p_note text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare c text;
begin
  if not public.is_admin() then raise exception 'Brak uprawnień.'; end if;
  c := upper(substr(encode(gen_random_bytes(6), 'hex'), 1, 8));
  insert into public.invites (code, note) values (c, nullif(trim(p_note), ''));
  return c;
end $$;

-- założyciel: blokada / abonament salonu
create or replace function public.admin_update_salon(p_id uuid, p_active boolean, p_paid_until date) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Brak uprawnień.'; end if;
  update public.salons set active = p_active, paid_until = p_paid_until where id = p_id;
end $$;

-- założyciel: przegląd wszystkich salonów
create or replace function public.admin_stats()
returns table (id uuid, name text, owner_email text, active boolean, paid_until date, created_at timestamptz,
               n_clients bigint, n_surveys bigint, n_appts bigint, last_activity timestamptz)
language sql stable security definer set search_path = public as $$
  select s.id, s.name, s.owner_email, s.active, s.paid_until, s.created_at,
         count(r.id) filter (where r.kind = 'clients'),
         count(r.id) filter (where r.kind = 'surveys'),
         count(r.id) filter (where r.kind = 'appts'),
         max(r.updated_at)
  from public.salons s left join public.records r on r.salon_id = s.id
  where public.is_admin()
  group by s.id
  order by s.created_at desc;
$$;

grant execute on function public.redeem_invite(text, text), public.admin_create_invite(text),
  public.admin_update_salon(uuid, boolean, date), public.admin_stats(),
  public.is_admin(), public.is_member(uuid), public.salon_writable(uuid) to authenticated;
revoke execute on function public.admin_create_invite(text) from anon;
revoke execute on function public.admin_update_salon(uuid, boolean, date) from anon;
revoke execute on function public.admin_stats() from anon;
revoke execute on function public.redeem_invite(text, text) from anon;

-- zmiany na żywo między urządzeniami
do $$ begin
  alter publication supabase_realtime add table public.records;
exception when others then null; end $$;

-- =====================================================================
--  PO ZAŁOŻENIU SWOJEGO KONTA W APLIKACJI uruchom (z Twoim e-mailem):
--
--  insert into public.admins (user_id)
--  select id from auth.users where email = 'twoj@email.pl';
-- =====================================================================
