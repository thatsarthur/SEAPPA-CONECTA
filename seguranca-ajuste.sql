-- SEAPPA Conecta — ajuste pós-RLS + auditoria das políticas antigas
-- Rode no Supabase: SQL Editor -> New query -> cole tudo -> Run.

-- A função meu_papel precisa poder ser executada por quem consulta,
-- senão a política nega tudo (inclusive a equipe). Ela só devolve o
-- papel do próprio usuário logado; para visitante, devolve nulo.
grant execute on function public.meu_papel() to anon, authenticated;

-- Auditoria: mostra a regra completa de cada política existente,
-- para conferir se alguma política antiga (ler, adm, p, ins, del...)
-- está permissiva demais. Me manda print do resultado.
select tablename as tabela, policyname as politica, cmd as operacao,
       roles as quem, qual as regra_leitura, with_check as regra_escrita
from pg_policies
where schemaname = 'public'
order by tablename, policyname;
