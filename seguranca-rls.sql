-- SEAPPA Conecta — segurança: RLS em todas as tabelas + políticas de isolamento
-- Rode no Supabase: SQL Editor -> New query -> cole tudo -> Run.
-- Seguro rodar mais de uma vez. Não usa nem expõe chave secret/service_role.

-- 1) Liga o RLS em TODAS as tabelas do schema public
do $$
declare t record;
begin
  for t in select tablename from pg_tables where schemaname = 'public'
  loop
    execute format('alter table public.%I enable row level security', t.tablename);
  end loop;
end $$;

-- 2) Papel do usuário logado (lido do próprio perfil, sem recursão)
create or replace function public.meu_papel()
returns text language sql stable security definer set search_path = public as $$
  select papel from public.perfis where id = auth.uid() and ativo
$$;

-- 3) Políticas por tabela (só onde a tabela existe)
do $$
begin
  -- Serviços: catálogo público, leitura para todos; escrita só admin
  if to_regclass('public.servicos') is not null then
    drop policy if exists servicos_select_publico on public.servicos;
    create policy servicos_select_publico on public.servicos
      for select using (true);
    drop policy if exists servicos_escrita_admin on public.servicos;
    create policy servicos_escrita_admin on public.servicos
      for all using (public.meu_papel() = 'admin')
      with check (public.meu_papel() = 'admin');
  end if;

  -- Perfis: cada um vê o próprio; equipe vê os demais para gestão
  if to_regclass('public.perfis') is not null then
    drop policy if exists perfis_select on public.perfis;
    create policy perfis_select on public.perfis
      for select using (
        id = auth.uid()
        or public.meu_papel() in ('admin','gestor','servidor')
      );
    drop policy if exists perfis_insert_proprio on public.perfis;
    create policy perfis_insert_proprio on public.perfis
      for insert with check (id = auth.uid() and papel = 'cidadao');
    drop policy if exists perfis_update on public.perfis;
    create policy perfis_update on public.perfis
      for update using (id = auth.uid() or public.meu_papel() = 'admin')
      with check (
        public.meu_papel() = 'admin'
        or (id = auth.uid() and papel = 'cidadao')
      );
  end if;

  -- Solicitações (inclui denúncias): cidadão NÃO lê direto da tabela.
  -- Ele registra e consulta só pelas funções registrar/consultar (protocolo + código).
  -- Leitura e atualização diretas: só equipe ativa.
  if to_regclass('public.solicitacoes') is not null then
    drop policy if exists solicitacoes_select_equipe on public.solicitacoes;
    create policy solicitacoes_select_equipe on public.solicitacoes
      for select using (public.meu_papel() in ('admin','gestor','servidor'));
    drop policy if exists solicitacoes_update_equipe on public.solicitacoes;
    create policy solicitacoes_update_equipe on public.solicitacoes
      for update using (public.meu_papel() in ('admin','gestor','servidor'))
      with check (public.meu_papel() in ('admin','gestor','servidor'));
  end if;

  -- Histórico: só equipe
  if to_regclass('public.historico') is not null then
    drop policy if exists historico_select_equipe on public.historico;
    create policy historico_select_equipe on public.historico
      for select using (public.meu_papel() in ('admin','gestor','servidor'));
    drop policy if exists historico_insert_equipe on public.historico;
    create policy historico_insert_equipe on public.historico
      for insert with check (public.meu_papel() in ('admin','gestor','servidor'));
  end if;

  -- Notificações: só as próprias
  if to_regclass('public.notificacoes') is not null then
    drop policy if exists notificacoes_select_propria on public.notificacoes;
    create policy notificacoes_select_propria on public.notificacoes
      for select using (usuario_id = auth.uid());
    drop policy if exists notificacoes_update_propria on public.notificacoes;
    create policy notificacoes_update_propria on public.notificacoes
      for update using (usuario_id = auth.uid())
      with check (usuario_id = auth.uid());
  end if;
end $$;

-- 4) Conferência: toda tabela public com RLS ligado e suas políticas
select c.relname as tabela, c.relrowsecurity as rls_ligado,
       coalesce(string_agg(p.polname, ', ' order by p.polname), '(sem política = ninguém acessa)') as politicas
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
left join pg_policy p on p.polrelid = c.oid
where n.nspname = 'public' and c.relkind = 'r'
group by c.relname, c.relrowsecurity
order by c.relname;
