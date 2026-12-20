-- =========================================================
-- Fila virtual · Steicy Trenzas
-- Pega TODO este archivo en Supabase → SQL Editor → Run.
-- Se puede correr una sola vez en un proyecto nuevo.
-- =========================================================

create extension if not exists pgcrypto;

-- ---------- Tablas ----------

create table if not exists public.settings (
  id          int primary key default 1 check (id = 1),
  is_open     boolean not null default true,      -- Steicy abre/cierra la fila a mano
  auto_close  boolean not null default true,      -- cierre automático a la hora de abajo
  close_time  time    not null default '14:00',   -- 2:00 p. m.
  qr_url      text                                -- imagen del QR de pago (Storage)
);
insert into public.settings (id) values (1) on conflict do nothing;

create table if not exists public.services (
  id              text primary key,
  label           text not null,
  minutes         int  not null check (minutes between 5 and 600),
  available_until date,                            -- ej. trenzas sueltas hasta el 20 dic
  active          boolean not null default true,
  sort            int not null default 0
);
insert into public.services (id, label, minutes, available_until, sort) values
  ('ts', 'Trenzas sueltas',          240, '2026-12-20', 1),
  ('tw', 'Trenzas pegadas (mujer)',  120, null,         2),
  ('tm', 'Trenzas (hombre)',          60, null,         3),
  ('pe', 'Peinado',                   45, null,         4),
  ('pa', 'Pestañas',                  60, null,         5)
on conflict do nothing;

create table if not exists public.bank_accounts (
  id           bigint generated always as identity primary key,
  bank         text not null,
  account_type text not null,
  number       text not null,
  holder       text not null,
  sort         int  not null default 0,
  created_at   timestamptz not null default now()
);

create table if not exists public.tickets (
  id          bigint generated always as identity primary key,
  token       uuid not null default gen_random_uuid() unique,  -- llave secreta del ticket de la clienta
  day         date not null default (now() at time zone 'America/Santo_Domingo')::date,
  num         int  not null,
  name        text not null check (char_length(name) between 1 and 40),
  phone       text check (char_length(phone) <= 20),
  service_id  text not null references public.services(id),
  status      text not null default 'waiting'
              check (status in ('waiting','serving','done','left','removed')),
  created_at  timestamptz not null default now(),
  called_at   timestamptz,
  finished_at timestamptz,
  unique (day, num)
);
create index if not exists tickets_day_status_num on public.tickets (day, status, num);

-- ---------- Seguridad (RLS) ----------
-- Público (clientas): puede LEER ajustes, servicios y cuentas. NO puede leer la tabla de tickets.
-- Autenticado (solo Steicy: desactiva los registros públicos, ver README): acceso total.

alter table public.settings      enable row level security;
alter table public.services      enable row level security;
alter table public.bank_accounts enable row level security;
alter table public.tickets       enable row level security;

create policy "lectura publica"  on public.settings      for select to anon, authenticated using (true);
create policy "lectura publica"  on public.services      for select to anon, authenticated using (true);
create policy "lectura publica"  on public.bank_accounts for select to anon, authenticated using (true);

create policy "steicy todo" on public.settings      for all to authenticated using (true) with check (true);
create policy "steicy todo" on public.services      for all to authenticated using (true) with check (true);
create policy "steicy todo" on public.bank_accounts for all to authenticated using (true) with check (true);
create policy "steicy todo" on public.tickets       for all to authenticated using (true) with check (true);

-- ---------- Funciones para las clientas (sin login) ----------

-- Tomar turno
create or replace function public.take_ticket(p_name text, p_phone text, p_service text)
returns table (token uuid, num int)
language plpgsql security definer set search_path = public as $$
#variable_conflict use_column
declare
  s      public.settings;
  svc    public.services;
  v_day  date := (now() at time zone 'America/Santo_Domingo')::date;
  v_time time := (now() at time zone 'America/Santo_Domingo')::time;
  v_num  int;
  v_phone text := left(regexp_replace(coalesce(p_phone, ''), '[^0-9+]', '', 'g'), 20);
begin
  select * into s from public.settings where id = 1;
  if not s.is_open or (s.auto_close and v_time >= s.close_time) then
    raise exception 'FILA_CERRADA';
  end if;

  select * into svc from public.services where id = p_service and active;
  if svc.id is null or (svc.available_until is not null and v_day > svc.available_until) then
    raise exception 'SERVICIO_NO_DISPONIBLE';
  end if;

  if char_length(trim(coalesce(p_name, ''))) = 0 then
    raise exception 'NOMBRE_REQUERIDO';
  end if;

  -- Si ese mismo WhatsApp ya tiene un turno activo hoy, devuelve ese (evita turnos repetidos)
  if v_phone <> '' then
    return query
      select t.token, t.num from public.tickets t
      where t.day = v_day and t.phone = v_phone and t.status in ('waiting','serving')
      limit 1;
    if found then return; end if;
  end if;

  -- Freno simple contra abuso: máximo 150 turnos por día
  if (select count(*) from public.tickets t where t.day = v_day) >= 150 then
    raise exception 'LIMITE_DIARIO';
  end if;

  perform pg_advisory_xact_lock(hashtext('tickets' || v_day::text));
  select coalesce(max(t.num), 0) + 1 into v_num from public.tickets t where t.day = v_day;

  return query
    insert into public.tickets (day, num, name, phone, service_id)
    values (v_day, v_num, left(trim(p_name), 40), nullif(v_phone, ''), p_service)
    returning tickets.token, tickets.num;
end $$;

-- Estado del ticket de una clienta (con su llave secreta)
create or replace function public.ticket_status(p_token uuid)
returns table (num int, name text, service text, status text, ahead int, wait_min int)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
declare
  t       public.tickets;
  v_ahead int;
  v_wait  numeric;
begin
  select * into t from public.tickets where token = p_token;
  if t.id is null then return; end if;

  select count(*),
         coalesce(sum(case when x.status = 'serving' then sv.minutes / 2.0 else sv.minutes end), 0)
    into v_ahead, v_wait
    from public.tickets x
    join public.services sv on sv.id = x.service_id
   where x.day = t.day and x.id <> t.id
     and (x.status = 'serving' or (x.status = 'waiting' and x.num < t.num));

  return query select
    t.num, t.name,
    (select label from public.services where id = t.service_id),
    t.status,
    case when t.status = 'waiting' then v_ahead else 0 end,
    case when t.status = 'waiting' then round(v_wait)::int else 0 end;
end $$;

-- Salir de la fila
create or replace function public.leave_ticket(p_token uuid)
returns void
language sql security definer set search_path = public as $$
  update public.tickets set status = 'left', finished_at = now()
   where token = p_token and status = 'waiting';
$$;

-- Tablero para la pantalla del local (solo primer nombre)
create or replace function public.public_board()
returns table (num int, first_name text, status text)
language sql stable security definer set search_path = public as $$
  select t.num, split_part(t.name, ' ', 1), t.status
    from public.tickets t
   where t.day = (now() at time zone 'America/Santo_Domingo')::date
     and t.status in ('serving','waiting')
   order by (t.status = 'serving') desc, t.num
   limit 8;
$$;

-- ---------- Funciones solo para Steicy ----------

-- Terminar a la actual y llamar a la siguiente
create or replace function public.call_next()
returns void
language plpgsql security invoker set search_path = public as $$
declare v_day date := (now() at time zone 'America/Santo_Domingo')::date;
begin
  update public.tickets set status = 'done', finished_at = now()
   where day = v_day and status = 'serving';
  update public.tickets set status = 'serving', called_at = now()
   where id = (select id from public.tickets
                where day = v_day and status = 'waiting'
                order by num limit 1);
end $$;

-- Anotar a alguien que llegó sin celular (funciona aunque la fila esté cerrada)
create or replace function public.add_walkin(p_name text, p_service text, p_phone text default null)
returns int
language plpgsql security invoker set search_path = public as $$
declare v_day date := (now() at time zone 'America/Santo_Domingo')::date; v_num int;
begin
  perform pg_advisory_xact_lock(hashtext('tickets' || v_day::text));
  select coalesce(max(num), 0) + 1 into v_num from public.tickets where day = v_day;
  insert into public.tickets (day, num, name, phone, service_id)
  values (v_day, v_num, left(trim(p_name), 40),
          nullif(left(regexp_replace(coalesce(p_phone, ''), '[^0-9+]', '', 'g'), 20), ''),
          p_service);
  return v_num;
end $$;

-- ---------- Permisos de las funciones ----------
revoke all on function public.take_ticket(text, text, text)  from public;
revoke all on function public.ticket_status(uuid)            from public;
revoke all on function public.leave_ticket(uuid)             from public;
revoke all on function public.public_board()                 from public;
revoke all on function public.call_next()                    from public;
revoke all on function public.add_walkin(text, text, text)   from public;

grant execute on function public.take_ticket(text, text, text) to anon, authenticated;
grant execute on function public.ticket_status(uuid)           to anon, authenticated;
grant execute on function public.leave_ticket(uuid)            to anon, authenticated;
grant execute on function public.public_board()                to anon, authenticated;
grant execute on function public.call_next()                   to authenticated;
grant execute on function public.add_walkin(text, text, text)  to authenticated;

-- ---------- Storage para el QR de pago ----------
insert into storage.buckets (id, name, public) values ('publico', 'publico', true)
on conflict (id) do nothing;

create policy "steicy sube archivos"   on storage.objects for insert to authenticated with check (bucket_id = 'publico');
create policy "steicy cambia archivos" on storage.objects for update to authenticated using (bucket_id = 'publico');
create policy "steicy borra archivos"  on storage.objects for delete to authenticated using (bucket_id = 'publico');
