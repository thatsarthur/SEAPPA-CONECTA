-- SEAPPA Conecta — alertas de novidade no WhatsApp do cidadão
-- Rode no Supabase: SQL Editor -> New query -> cole tudo -> Run.
--
-- Como funciona: toda mudança de status ou providência pública entra
-- numa fila (whatsapp_fila). O envio de verdade precisa de um provedor
-- oficial de WhatsApp (Meta Cloud API ou similar) ligado a essa fila —
-- sem provedor, nada é enviado e a fila só acumula (dá pra ligar depois
-- sem perder os avisos gerados daqui pra frente).

create table if not exists public.whatsapp_fila (
  id bigint generated always as identity primary key,
  solicitacao_id uuid,
  protocolo text,
  telefone text not null,
  mensagem text not null,
  enviado boolean not null default false,
  criado_em timestamptz not null default now(),
  enviado_em timestamptz
);
alter table public.whatsapp_fila enable row level security;
drop policy if exists whatsapp_fila_admin on public.whatsapp_fila;
create policy whatsapp_fila_admin on public.whatsapp_fila
  for all using (public.meu_papel() = 'admin')
  with check (public.meu_papel() = 'admin');

create or replace function public.alertar_whatsapp()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  -- Só alerta quem autorizou e deixou telefone
  if new.telefone is null or new.descricao not like '%Alertas WhatsApp: sim%' then
    return new;
  end if;
  if tg_op = 'INSERT' then
    insert into public.whatsapp_fila (solicitacao_id, protocolo, telefone, mensagem)
    values (new.id, new.protocolo, new.telefone,
      'SEAPPA Conecta: recebemos sua solicitação ' || new.protocolo ||
      '. Guarde o protocolo e o código privado para acompanhar pelo site. ' ||
      'Avisaremos aqui quando houver novidade.');
  elsif tg_op = 'UPDATE' and new.status is distinct from old.status then
    insert into public.whatsapp_fila (solicitacao_id, protocolo, telefone, mensagem)
    values (new.id, new.protocolo, new.telefone,
      'SEAPPA Conecta: novidade na sua solicitação ' || new.protocolo ||
      ' — novo status: ' || new.status ||
      '. Acompanhe pelo site com protocolo e código privado.');
  end if;
  return new;
end $$;

drop trigger if exists trg_alertar_whatsapp on public.solicitacoes;
create trigger trg_alertar_whatsapp
  after insert or update of status on public.solicitacoes
  for each row execute function public.alertar_whatsapp();
