-- SEAPPA Conecta — fechamento da auditoria de políticas
-- Rode no Supabase: SQL Editor -> New query -> cole tudo -> Run.

-- 1) Notificações: a política antiga "ler" deixava quem é do setor
--    ver notificação dos outros. Fica só a própria.
drop policy if exists ler on public.notificacoes;

-- 2) Configurações: a regra antiga pedia papel 'administrador',
--    mas o papel real é 'admin' — ninguém passava, nem o admin.
drop policy if exists configuracoes_admin on public.configuracoes;
create policy configuracoes_admin on public.configuracoes
  for all using (public.meu_papel() = 'admin')
  with check (public.meu_papel() = 'admin');

-- Conferência rápida das duas tabelas ajustadas
select tablename as tabela, policyname as politica, cmd as operacao, qual as regra
from pg_policies
where schemaname = 'public' and tablename in ('notificacoes','configuracoes')
order by tablename, policyname;
