-- Novos serviços da Pesca
insert into public.servicos (id, setor_id, nome, anonimo) values
  ('pesca_apoio_colonias','pesca','Apoio às colônias e associações',false),
  ('pesca_transporte','pesca','Transporte para lideranças',false),
  ('pesca_carteira_rg','pesca','Carteira RG do pescador',false),
  ('pesca_freezer','pesca','Freezer para colônias e associações',false)
on conflict (id) do update set nome = excluded.nome, setor_id = excluded.setor_id;
insert into public.funcao_servicos (funcao, servico_id) values
  ('pesca','pesca_apoio_colonias'),
  ('pesca','pesca_transporte'),
  ('pesca','pesca_carteira_rg'),
  ('pesca','pesca_freezer')
on conflict do nothing;
