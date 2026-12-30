-- Castração: quarta e quinta, máximo 10 por dia
-- Rode no Supabase: SQL Editor > New query > cole > Run
create or replace function public.contar_castracoes(p_data date)
returns integer language sql security definer set search_path = public stable as $$
  select count(*)::int from public.solicitacoes
  where servico_id = 'castracao'
    and status not in ('Indeferida','Concluída')
    and descricao like '%Data da castração: ' || p_data::text || '%';
$$;
revoke all on function public.contar_castracoes(date) from public;
grant execute on function public.contar_castracoes(date) to anon, authenticated;

create or replace function public.travar_agenda_castracao()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_data date; v_total integer;
begin
  if new.servico_id = 'castracao' then
    v_data := substring(new.descricao from 'Data da castração: ([0-9]{4}-[0-9]{2}-[0-9]{2})')::date;
    if v_data is null then
      raise exception 'Informe a data da castração.';
    end if;
    if extract(isodow from v_data) not in (3,4) then
      raise exception 'Castração só às quartas e quintas.';
    end if;
    perform pg_advisory_xact_lock(hashtext('castracao-' || v_data::text));
    select count(*) into v_total from public.solicitacoes
    where servico_id = 'castracao' and status not in ('Indeferida','Concluída')
      and descricao like '%Data da castração: ' || v_data::text || '%';
    if v_total >= 10 then
      raise exception 'Esse dia já fechou as 10 castrações.';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists trg_travar_agenda_castracao on public.solicitacoes;
create trigger trg_travar_agenda_castracao
before insert on public.solicitacoes
for each row execute function public.travar_agenda_castracao();
