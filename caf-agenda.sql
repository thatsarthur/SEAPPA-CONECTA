-- SEAPPA Conecta — agenda do CAF: no máximo 5 visitas por dia útil
-- Rode no Supabase: SQL Editor -> New query -> cole tudo -> Run.

-- Conta quantos agendamentos do CAF já existem numa data.
-- Devolve só o número, sem expor dado de ninguém.
create or replace function public.contar_agendamentos_caf(p_data date)
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.solicitacoes
  where servico_id = 'caf'
    and descricao like '%Data da visita: ' || to_char(p_data, 'YYYY-MM-DD') || '%'
    and status not in ('Indeferida', 'Concluída')
$$;
grant execute on function public.contar_agendamentos_caf(date) to anon, authenticated;
