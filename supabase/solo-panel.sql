-- Solo la cuenta del panel de Steicy (ya aplicado en Supabase, no hace falta correrlo otra vez).
-- 1) Nadie puede crear cuentas nuevas salvo panel@steicytrenzas.com
--    (equivale a desactivar "Allow new users to sign up").
-- 2) Las reglas que antes servían a cualquier cuenta con sesión ahora sirven solo a esa cuenta.

create or replace function public.solo_cuenta_panel()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if lower(coalesce(new.email, '')) <> 'panel@steicytrenzas.com' then
    raise exception 'Registro cerrado';
  end if;
  return new;
end $$;
revoke all on function public.solo_cuenta_panel() from public, anon, authenticated;

drop trigger if exists solo_cuenta_panel on auth.users;
create trigger solo_cuenta_panel before insert on auth.users
  for each row execute function public.solo_cuenta_panel();

create or replace function public.es_steicy()
returns boolean language sql stable set search_path = '' as $$
  select coalesce(lower(auth.jwt() ->> 'email') = 'panel@steicytrenzas.com', false)
$$;

drop policy if exists "steicy todo" on public.settings;
drop policy if exists "steicy todo" on public.services;
drop policy if exists "steicy todo" on public.bank_accounts;
drop policy if exists "steicy todo" on public.tickets;
create policy "steicy todo" on public.settings      for all to authenticated using ((select public.es_steicy())) with check ((select public.es_steicy()));
create policy "steicy todo" on public.services      for all to authenticated using ((select public.es_steicy())) with check ((select public.es_steicy()));
create policy "steicy todo" on public.bank_accounts for all to authenticated using ((select public.es_steicy())) with check ((select public.es_steicy()));
create policy "steicy todo" on public.tickets       for all to authenticated using ((select public.es_steicy())) with check ((select public.es_steicy()));

drop policy if exists "steicy sube archivos" on storage.objects;
drop policy if exists "steicy cambia archivos" on storage.objects;
drop policy if exists "steicy borra archivos" on storage.objects;
create policy "steicy sube archivos"   on storage.objects for insert to authenticated with check (bucket_id = 'publico' and (select public.es_steicy()));
create policy "steicy cambia archivos" on storage.objects for update to authenticated using (bucket_id = 'publico' and (select public.es_steicy()));
create policy "steicy borra archivos"  on storage.objects for delete to authenticated using (bucket_id = 'publico' and (select public.es_steicy()));
