-- SEAPPA Conecta: execute uma vez no SQL Editor de um projeto Supabase novo
create table setores (id text primary key, nome text not null);
create table servicos (id text primary key, setor_id text not null references setores, nome text not null, anonimo boolean not null default false);
create table perfis (id uuid primary key references auth.users on delete cascade, nome text not null, cpf text unique,
  papel text not null default 'cidadao' check (papel in ('cidadao','servidor','gestor','admin')), ativo boolean not null default true);
create table perfil_setores (perfil_id uuid references perfis on delete cascade, setor_id text references setores, primary key (perfil_id, setor_id));
create table protocolo_contador (ano int primary key, ultimo int not null);
create table config (id int primary key default 1 check (id=1), dias_sem_movimento int not null default 7);
create table solicitacoes (
  id uuid primary key default gen_random_uuid(), protocolo text unique not null, codigo_hash text not null,
  servico_id text not null references servicos, setor_id text not null references setores, cidadao_id uuid references perfis,
  nome text, cpf text, telefone text, email text, comunidade text not null, endereco text not null, descricao text not null,
  status text not null default 'Recebida' check (status in ('Recebida','Em análise','Em atendimento','Aguardando informações','Concluída','Indeferida')),
  responsavel_id uuid references perfis, criado_em timestamptz not null default now(), atualizado_em timestamptz not null default now());
create table historico (id bigint generated always as identity primary key, solicitacao_id uuid not null references solicitacoes on delete cascade,
  autor_id uuid default auth.uid(), tipo text not null, texto text not null, publico boolean not null default false,
  criado_em timestamptz not null default now(), check (not (tipo='observacao' and publico)));
create table anexos (id uuid primary key default gen_random_uuid(), solicitacao_id uuid not null references solicitacoes on delete cascade,
  caminho text not null, criado_em timestamptz default now());
create table notificacoes (id bigint generated always as identity primary key, usuario_id uuid references perfis, setor_id text references setores,
  solicitacao_id uuid references solicitacoes on delete cascade, mensagem text not null, lida boolean default false, criado_em timestamptz default now());

insert into setores values ('agricultura','Agricultura'),('pesca','Pesca'),('animal','Proteção Animal');
insert into config default values;
insert into servicos (id,setor_id,nome,anonimo) values
('trator','agricultura','Trator e máquinas agrícolas',false),('sementes','agricultura','Sementes',false),
('assistencia','agricultura','Assistência técnica rural',false),('cad_agricultor','agricultura','Cadastro de agricultor',false),
('agro_outros','agricultura','Outras demandas agrícolas',false),
('cad_pescador','pesca','Cadastro de pescador',false),('pesca_atend','pesca','Solicitação de atendimento',false),
('pesca_comunidade','pesca','Demanda de comunidade pesqueira',false),('pesca_outros','pesca','Outras demandas da pesca',false),
('maus_tratos','animal','Denúncia de maus-tratos',true),('abandono','animal','Animal abandonado',false),
('castracao','animal','Solicitação de castração',false),('veterinario','animal','Atendimento veterinário',false),
('resgate','animal','Registro de animal resgatado',false),('animal_outros','animal','Outras demandas de proteção animal',false);

-- Funções de permissão
create function meu_papel() returns text language sql stable security definer set search_path=public as
$$ select papel from perfis where id=auth.uid() and ativo $$;
create function ve_setor(s text) returns boolean language sql stable security definer set search_path=public as
$$ select coalesce(meu_papel()='admin' or (meu_papel() in ('gestor','servidor') and exists(select 1 from perfil_setores where perfil_id=auth.uid() and setor_id=s)),false) $$;
create function atende(s text) returns boolean language sql stable security definer set search_path=public as
$$ select coalesce(meu_papel() in ('admin','servidor') and ve_setor(s),false) $$;

-- O CPF vem do identificador de login; o papel nunca vem do cliente
create function novo_usuario() returns trigger language plpgsql security definer set search_path=public as $$
begin
  insert into perfis(id,nome,cpf) values (new.id, coalesce(new.raw_user_meta_data->>'nome','Sem nome'),
    case when split_part(new.email,'@',1) ~ '^\d{11}$' then split_part(new.email,'@',1) end);
  return new;
end $$;
create trigger ao_criar_usuario after insert on auth.users for each row execute function novo_usuario();

create function registrar(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare s servicos; anon boolean; a int := extract(year from now() at time zone 'America/Recife'); n int;
  prot text; cod text := upper(left(replace(gen_random_uuid()::text,'-',''),12)); novo uuid;
begin
  select * into s from servicos where id=p->>'servico';
  if s.id is null then raise exception 'Serviço inválido'; end if;
  anon := s.anonimo and coalesce((p->>'anonimo')::boolean,false);
  if length(trim(coalesce(p->>'descricao',''))) not between 10 and 4000 then raise exception 'Descreva com 10 a 4000 caracteres'; end if;
  if length(trim(coalesce(p->>'comunidade',''))) not between 2 and 120 or length(trim(coalesce(p->>'endereco',''))) not between 3 and 300
    then raise exception 'Informe comunidade e localização'; end if;
  if not anon and (length(trim(coalesce(p->>'nome',''))) not between 3 and 120 or coalesce(p->>'telefone','') !~ '^\d{10,11}$')
    then raise exception 'Informe nome e telefone com DDD'; end if;
  if s.id in ('cad_agricultor','cad_pescador') and coalesce(p->>'cpf','') !~ '^\d{11}$' then raise exception 'CPF obrigatório'; end if;
  insert into protocolo_contador values (a,1) on conflict (ano) do update set ultimo=protocolo_contador.ultimo+1 returning ultimo into n;
  prot := 'SEP-'||a||'-'||lpad(n::text,5,'0');
  insert into solicitacoes(protocolo,codigo_hash,servico_id,setor_id,cidadao_id,nome,cpf,telefone,email,comunidade,endereco,descricao)
  values (prot, encode(sha256(convert_to(cod,'UTF8')),'hex'), s.id, s.setor_id, case when not anon then (select id from perfis where id=auth.uid()) end,
    case when not anon then p->>'nome' end, case when not anon and s.id in ('cad_agricultor','cad_pescador') then p->>'cpf' end,
    case when not anon then p->>'telefone' end, case when not anon then left(p->>'email',160) end,
    trim(p->>'comunidade'), trim(p->>'endereco'), trim(p->>'descricao')) returning id into novo;
  insert into historico(solicitacao_id,autor_id,tipo,texto,publico) values (novo,null,'status','Solicitação recebida',true);
  insert into notificacoes(setor_id,solicitacao_id,mensagem) values (s.setor_id,novo,'Nova solicitação '||prot);
  if not anon and auth.uid() is not null then
    insert into notificacoes(usuario_id,solicitacao_id,mensagem) values (auth.uid(),novo,'Protocolo '||prot||' registrado'); end if;
  return jsonb_build_object('protocolo',prot,'codigo',cod,'criado_em',now());
end $$;

create function consultar(p_protocolo text, p_codigo text) returns jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object('protocolo',s.protocolo,'aberta',s.criado_em,'tipo',v.nome,'setor',t.nome,'status',s.status,'atualizada',s.atualizado_em,
    'historico',(select coalesce(jsonb_agg(jsonb_build_object('texto',h.texto,'em',h.criado_em) order by h.id),'[]') from historico h where h.solicitacao_id=s.id and h.publico))
  from solicitacoes s join servicos v on v.id=s.servico_id join setores t on t.id=s.setor_id
  where s.protocolo=upper(trim(p_protocolo)) and s.codigo_hash=encode(sha256(convert_to(upper(trim(p_codigo)),'UTF8')),'hex') $$;

-- Automações: histórico e notificações
create function ao_alterar() returns trigger language plpgsql security definer set search_path=public as $$
begin
  new.atualizado_em := now();
  if new.status<>old.status then
    insert into historico(solicitacao_id,tipo,texto,publico) values (new.id,'status','Status alterado para '||new.status,true);
    if new.cidadao_id is not null then insert into notificacoes(usuario_id,solicitacao_id,mensagem)
      values (new.cidadao_id,new.id,new.protocolo||': '||new.status); end if;
  end if;
  if new.responsavel_id is distinct from old.responsavel_id then
    insert into historico(solicitacao_id,tipo,texto) values (new.id,'responsavel',
      'Responsável: '||coalesce((select nome from perfis where id=new.responsavel_id),'nenhum'));
  end if;
  return new;
end $$;
create trigger alteracao before update on solicitacoes for each row execute function ao_alterar();

create function alertar_paradas() returns void language sql security definer set search_path=public as $$
  insert into notificacoes(setor_id,solicitacao_id,mensagem)
  select s.setor_id,s.id,'Sem movimentação: '||s.protocolo from solicitacoes s, config c
  where s.status not in ('Concluída','Indeferida') and s.atualizado_em < now()-make_interval(days=>c.dias_sem_movimento)
    and not exists(select 1 from historico h where h.solicitacao_id=s.id and h.criado_em > now()-make_interval(days=>c.dias_sem_movimento))
    and not exists(select 1 from notificacoes n where n.solicitacao_id=s.id and n.mensagem like 'Sem mov%' and n.criado_em>now()-interval '1 day') $$;

-- Segurança: tudo fechado, liberando só o necessário
do $$ declare t text; begin
  foreach t in array array['setores','servicos','perfis','perfil_setores','protocolo_contador','config','solicitacoes','historico','anexos','notificacoes']
  loop execute format('alter table %I enable row level security',t); execute format('revoke all on %I from anon, authenticated',t); end loop; end $$;
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function registrar(jsonb), consultar(text,text) to anon, authenticated;
grant execute on function meu_papel(), ve_setor(text), atende(text) to authenticated;

grant select on setores, servicos to anon, authenticated;
create policy p on setores for select using (true);
create policy p on servicos for select using (true);
grant select on perfis, perfil_setores, solicitacoes, historico, notificacoes to authenticated;
create policy ler on perfis for select to authenticated using (id=auth.uid() or meu_papel() in ('admin','gestor','servidor'));
grant update (papel,ativo) on perfis to authenticated;
create policy adm on perfis for update to authenticated using (meu_papel()='admin');
grant insert, delete on perfil_setores to authenticated;
create policy ler on perfil_setores for select to authenticated using (perfil_id=auth.uid() or meu_papel()='admin');
create policy adm on perfil_setores for all to authenticated using (meu_papel()='admin') with check (meu_papel()='admin');
create policy ler on solicitacoes for select to authenticated using (cidadao_id=auth.uid() or ve_setor(setor_id));
grant update (status,responsavel_id), delete on solicitacoes to authenticated;
create policy upd on solicitacoes for update to authenticated using (atende(setor_id));
create policy del on solicitacoes for delete to authenticated using (meu_papel()='admin');
create policy ler on historico for select to authenticated using (exists(select 1 from solicitacoes s where s.id=solicitacao_id and ve_setor(s.setor_id)));
grant insert (solicitacao_id,tipo,texto,publico) on historico to authenticated;
create policy ins on historico for insert to authenticated with check (autor_id=auth.uid() and tipo in ('observacao','providencia')
  and exists(select 1 from solicitacoes s where s.id=solicitacao_id and atende(s.setor_id)));
create policy ler on notificacoes for select to authenticated using (usuario_id=auth.uid() or ve_setor(setor_id));
