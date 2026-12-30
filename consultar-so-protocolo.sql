-- Consulta só pelo protocolo (sem código privado)
-- Rode no Supabase: SQL Editor > New query > cole > Run
create or replace function public.consultar_protocolo(p_protocolo text)
returns jsonb language sql security definer set search_path = public stable as $$
  select jsonb_build_object(
    'protocolo', s.protocolo,
    'tipo', coalesce(sv.nome, s.servico_id),
    'setor', coalesce(st.nome, s.setor_id),
    'status', s.status,
    'aberta', s.criado_em,
    'atualizada', s.atualizado_em,
    'historico', coalesce((
      select jsonb_agg(jsonb_build_object('em', h.criado_em, 'texto', h.texto) order by h.id)
      from public.historico h
      where h.solicitacao_id = s.id and h.publico
    ), '[]'::jsonb)
  )
  from public.solicitacoes s
  left join public.servicos sv on sv.id = s.servico_id
  left join public.setores st on st.id = s.setor_id
  where upper(s.protocolo) = upper(trim(p_protocolo))
  limit 1;
$$;
revoke all on function public.consultar_protocolo(text) from public;
grant execute on function public.consultar_protocolo(text) to anon, authenticated;
