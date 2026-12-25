-- Kontoer og løpeturer for Sone. Hver bruker ser bare sine egne rader.

create table public.profiles (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  -- Samtykke til å lagre løpeturer. Uten rad her kan ingenting lagres.
  runs_consent_at timestamptz not null default now(),
  -- Eget samtykke til puls. null betyr nei.
  heart_consent_at timestamptz
);

create table public.runs (
  id uuid primary key,
  user_id uuid not null default auth.uid() references public.profiles (user_id) on delete cascade,
  started_at timestamptz not null,
  ended_at timestamptz not null,
  active_seconds double precision not null check (active_seconds between 0 and 86400),
  distance_meters double precision not null check (distance_meters between 0 and 500000),
  completed boolean not null,
  program jsonb not null check (pg_column_size(program) < 65536),
  average_heart_rate double precision check (average_heart_rate between 20 and 260),
  seconds_in_zone jsonb check (pg_column_size(seconds_in_zone) < 4096),
  zone_boundaries jsonb check (pg_column_size(zone_boundaries) < 4096),
  check (ended_at >= started_at)
);

create index runs_user_started on public.runs (user_id, started_at desc);

alter table public.profiles enable row level security;
alter table public.runs enable row level security;

create policy "Egen profil" on public.profiles for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create policy "Egne løpeturer" on public.runs for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

revoke all on public.profiles, public.runs from anon, authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update, delete on public.runs to authenticated;

-- Puls lagres aldri uten samtykke, uansett hva appen sender.
create function public.strip_heart_data() returns trigger
language plpgsql set search_path = '' as $$
begin
  if not exists (
    select 1 from public.profiles p where p.user_id = new.user_id and p.heart_consent_at is not null
  ) then
    new.average_heart_rate := null;
    new.seconds_in_zone := null;
    new.zone_boundaries := null;
  end if;
  return new;
end $$;

create trigger strip_heart_data before insert or update on public.runs
  for each row execute function public.strip_heart_data();

-- Trekkes samtykket, slettes pulsen som allerede er lagret.
create function public.remove_heart_data() returns trigger
language plpgsql set search_path = '' as $$
begin
  update public.runs set average_heart_rate = null, seconds_in_zone = null, zone_boundaries = null
    where user_id = new.user_id;
  return null;
end $$;

create trigger remove_heart_data after update on public.profiles
  for each row when (old.heart_consent_at is not null and new.heart_consent_at is null)
  execute function public.remove_heart_data();

-- Sletter kontoen til den som er logget inn. Profil og løpeturer følger med.
create function public.delete_account() returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = auth.uid();
$$;

revoke all on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
revoke all on function public.strip_heart_data(), public.remove_heart_data() from public, anon, authenticated;
