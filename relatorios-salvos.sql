-- Relatórios gerados ficam salvos
create table if not exists public.relatorios (
  id bigint generated always as identity primary key,
  autor_id uuid references public.perfis(id),
  autor_nome text,
  titulo text not null,
  de date not null,
  ate date not null,
  geral boolean default false,
  resumo jsonb,
  itens jsonb not null default '[]'::jsonb,
  criado_em timestamptz default now()
);
alter table public.relatorios enable row level security;
drop policy if exists "relatorios_ler" on public.relatorios;
drop policy if exists "relatorios_criar" on public.relatorios;
drop policy if exists "relatorios_apagar" on public.relatorios;
-- Equipe ativa lê os próprios; admin e secretário leem todos
create policy "relatorios_ler" on public.relatorios for select
  using (public.meu_papel() in ('admin','gestor','servidor')
    and (autor_id = auth.uid() or public.meu_papel() = 'admin'
      or exists (select 1 from public.perfis p where p.id = auth.uid() and p.funcao = 'secretario')));
create policy "relatorios_criar" on public.relatorios for insert
  with check (public.meu_papel() in ('admin','gestor','servidor') and autor_id = auth.uid());
create policy "relatorios_apagar" on public.relatorios for delete
  using (autor_id = auth.uid() or public.meu_papel() = 'admin');
