create table if not exists public.agenda_servidor (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null default auth.uid(),
  tipo text not null check (tipo in ('compromisso','anotacao')),
  titulo text not null,
  data date,
  hora time,
  local text,
  texto text,
  criado_em timestamptz not null default now()
);
alter table public.agenda_servidor enable row level security;
drop policy if exists agenda_propria on public.agenda_servidor;
create policy agenda_propria on public.agenda_servidor
  for all to authenticated
  using (usuario_id = auth.uid()) with check (usuario_id = auth.uid());
