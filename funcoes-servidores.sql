-- SEAPPA Conecta — cadastro de servidor por FUNÇÃO (sem setor)
-- Cada função só enxerga as solicitações dos serviços dela. Trava no banco (RLS).
-- Rode no Supabase: SQL Editor -> New query -> cole tudo -> Run. Pode rodar de novo.

alter table public.perfis add column if not exists funcao text;

-- Serviço novo: Cadastro do CAF (aba própria no portal)
insert into public.servicos (id, setor_id, nome, anonimo)
values ('caf', 'agricultura', 'Cadastro do CAF', false)
on conflict (id) do nothing;

-- Mapa função -> serviços que ela recebe
create table if not exists public.funcao_servicos (
  funcao text not null,
  servico_id text not null,
  primary key (funcao, servico_id)
);
alter table public.funcao_servicos enable row level security;
drop policy if exists funcao_servicos_leitura on public.funcao_servicos;
create policy funcao_servicos_leitura on public.funcao_servicos
  for select using (true);
drop policy if exists funcao_servicos_admin on public.funcao_servicos;
create policy funcao_servicos_admin on public.funcao_servicos
  for all using (public.meu_papel() = 'admin')
  with check (public.meu_papel() = 'admin');

delete from public.funcao_servicos;
insert into public.funcao_servicos (funcao, servico_id) values
  -- Agrônomo com CAF: agricultura inteira + CAF
  ('agronomo_caf','trator'),('agronomo_caf','sementes'),('agronomo_caf','assistencia'),
  ('agronomo_caf','cad_agricultor'),('agronomo_caf','agro_outros'),('agronomo_caf','caf'),
  -- Agrônomo sem CAF e Diretor de agricultura: agricultura sem CAF
  ('agronomo','trator'),('agronomo','sementes'),('agronomo','assistencia'),
  ('agronomo','cad_agricultor'),('agronomo','agro_outros'),
  ('diretor_agricultura','trator'),('diretor_agricultura','sementes'),
  ('diretor_agricultura','assistencia'),('diretor_agricultura','cad_agricultor'),
  ('diretor_agricultura','agro_outros'),
  -- Engenheiro de pesca / Diretor de pesca: pesca inteira
  ('pesca','cad_pescador'),('pesca','pesca_atend'),
  ('pesca','pesca_comunidade'),('pesca','pesca_outros'),
  -- Secretaria: demandas gerais + proteção animal (denúncias e afins) + cadastros
  ('secretaria','agro_outros'),('secretaria','pesca_outros'),('secretaria','animal_outros'),
  ('secretaria','cad_agricultor'),('secretaria','cad_pescador'),
  ('secretaria','maus_tratos'),('secretaria','abandono'),('secretaria','castracao'),
  ('secretaria','veterinario'),('secretaria','resgate');
  -- Engenheiro ambiental: sem serviço por enquanto (definir depois).
  -- Secretário e admin: veem tudo (regra abaixo, sem precisar de mapa).

create or replace function public.minha_funcao()
returns text language sql stable security definer set search_path = public as $$
  select funcao from public.perfis where id = auth.uid() and ativo
$$;
grant execute on function public.minha_funcao() to anon, authenticated;

-- Quem pode ver/mexer numa solicitação:
-- admin e secretário veem tudo; servidor só os serviços da função dele;
-- cidadão só as próprias.
create or replace function public.pode_ver_servico(p_servico text, p_cidadao uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.meu_papel() = 'admin'
      or public.minha_funcao() = 'secretario'
      or p_cidadao = auth.uid()
      or exists (select 1 from public.funcao_servicos fs
                 where fs.funcao = public.minha_funcao()
                   and fs.servico_id = p_servico)
$$;
grant execute on function public.pode_ver_servico(text, uuid) to anon, authenticated;

-- Substitui as políticas antigas de solicitações pela regra por função
drop policy if exists ler on public.solicitacoes;
drop policy if exists upd on public.solicitacoes;
drop policy if exists solicitacoes_select on public.solicitacoes;
drop policy if exists solicitacoes_select_equipe on public.solicitacoes;
drop policy if exists solicitacoes_update_equipe on public.solicitacoes;
create policy solicitacoes_select_funcao on public.solicitacoes
  for select using (public.pode_ver_servico(servico_id, cidadao_id));
create policy solicitacoes_update_funcao on public.solicitacoes
  for update using (public.pode_ver_servico(servico_id, cidadao_id)
                    and public.meu_papel() in ('admin','gestor','servidor'))
  with check (public.pode_ver_servico(servico_id, cidadao_id)
                    and public.meu_papel() in ('admin','gestor','servidor'));

-- Cadastro de servidor grava a função (campo cargo guarda a função escolhida)
create or replace function public.solicitar_acesso_servidor(
  p_nome text, p_matricula text, p_cargo text, p_setor text)
returns void language plpgsql security definer set search_path = public as $$
begin
  insert into public.perfis (id, nome, papel, ativo, matricula, cargo, funcao, acesso_status)
  values (auth.uid(), p_nome, 'cidadao', false, p_matricula, p_cargo, p_cargo, 'pendente')
  on conflict (id) do update set
    nome = excluded.nome, matricula = excluded.matricula,
    cargo = excluded.cargo, funcao = excluded.funcao,
    acesso_status = 'pendente';
end $$;

-- Conferência do mapa
select funcao, string_agg(servico_id, ', ' order by servico_id) as servicos
from public.funcao_servicos group by funcao order by funcao;
