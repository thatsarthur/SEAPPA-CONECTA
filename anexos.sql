-- SEAPPA Conecta — anexos (foto/documento) nas solicitações e denúncias
-- Rode no Supabase: SQL Editor -> New query -> cole tudo -> Run.

-- Pasta privada de arquivos: ninguém acessa direto por link público
insert into storage.buckets (id, name, public, file_size_limit)
values ('anexos', 'anexos', false, 5242880)
on conflict (id) do update set public = false, file_size_limit = 5242880;

-- Cidadão (mesmo sem conta, denúncia anônima) pode ENVIAR anexo
drop policy if exists anexos_enviar on storage.objects;
create policy anexos_enviar on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'anexos');

-- Só equipe ativa pode ABRIR anexo (link assinado, expira em 1h)
drop policy if exists anexos_equipe_ler on storage.objects;
create policy anexos_equipe_ler on storage.objects
  for select to authenticated
  using (bucket_id = 'anexos'
         and public.meu_papel() in ('admin','gestor','servidor'));
