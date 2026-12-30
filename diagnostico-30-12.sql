-- SEAPPA Conecta — correções do diagnóstico de 30/12/2026
-- Rode no Supabase: SQL Editor > New query > cole tudo > Run

-- 1) Tabela dos posts automáticos do Instagram (estava faltando: erro 404 no site)
create table if not exists public.instagram_posts (
  id bigint generated always as identity primary key,
  permalink text not null unique,
  imagem text,
  publicado_em timestamptz not null default now()
);
alter table public.instagram_posts enable row level security;
drop policy if exists "instagram_posts leitura publica" on public.instagram_posts;
create policy "instagram_posts leitura publica" on public.instagram_posts
  for select to anon, authenticated using (true);
grant select on public.instagram_posts to anon, authenticated;

-- 2) Fila do WhatsApp: visitante não pode nem ler (hoje retorna vazio, mas tinha permissão)
revoke select, insert, update, delete on public.whatsapp_fila from anon;
revoke select, insert, update, delete on public.whatsapp_fila from authenticated;

-- 3) Índices pra aguentar volume (painel, filtros, CAF, histórico)
create index if not exists idx_solicitacoes_criado on public.solicitacoes (criado_em desc);
create index if not exists idx_solicitacoes_status on public.solicitacoes (status);
create index if not exists idx_solicitacoes_servico on public.solicitacoes (servico_id);
create index if not exists idx_solicitacoes_setor on public.solicitacoes (setor_id);
create index if not exists idx_historico_solicitacao on public.historico (solicitacao_id);
create index if not exists idx_perfis_acesso on public.perfis (acesso_status);
create index if not exists idx_notificacoes_usuario on public.notificacoes (usuario_id);

-- 4) CAF: trava atômica de 5 agendamentos/dia no banco
-- (sem isso, duas pessoas no mesmo segundo podem passar uma a mais)
create or replace function public.travar_agenda_caf()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_data text; v_total int;
begin
  if new.servico_id = 'caf' then
    v_data := substring(new.descricao from 'Data da visita: ([0-9]{4}-[0-9]{2}-[0-9]{2})');
    if v_data is not null then
      perform pg_advisory_xact_lock(hashtext('caf-' || v_data));
      select count(*) into v_total from public.solicitacoes
       where servico_id = 'caf'
         and descricao like '%Data da visita: ' || v_data || '%'
         and status not in ('Indeferida','Concluída');
      if v_total >= 5 then
        raise exception 'Esse dia já fechou os 5 agendamentos do CAF. Escolha outra data.';
      end if;
    end if;
  end if;
  return new;
end $$;
drop trigger if exists trg_travar_agenda_caf on public.solicitacoes;
create trigger trg_travar_agenda_caf before insert on public.solicitacoes
  for each row execute function public.travar_agenda_caf();

-- 5) Limpeza dos dados de teste do diagnóstico (protocolos SEP-2026-00004 a 00027
--    e perfis marcados TESTE DIAGNÓSTICO). Descomente pra apagar:
-- delete from public.historico where solicitacao_id in
--   (select id from public.solicitacoes where descricao like 'TESTE DIAGNÓSTICO%');
-- delete from public.solicitacoes where descricao like 'TESTE DIAGNÓSTICO%';
-- delete from public.perfis where nome like 'TESTE DIAGNÓSTICO%';
-- delete from auth.users where email in
--   (select email from auth.users where raw_user_meta_data->>'nome' like 'TESTE DIAGNÓSTICO%');
