-- Servidor ativo pode excluir solicitação da área que ele atende
drop policy if exists solicitacoes_excluir on public.solicitacoes;
create policy solicitacoes_excluir on public.solicitacoes
  for delete to authenticated
  using (public.pode_ver_solicitacao(servico_id, cidadao_id));
drop policy if exists historico_excluir on public.historico;
create policy historico_excluir on public.historico
  for delete to authenticated
  using (exists (select 1 from public.solicitacoes s
    where s.id = solicitacao_id
      and public.pode_ver_solicitacao(s.servico_id, s.cidadao_id)));
