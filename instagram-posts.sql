-- SEAPPA Conecta — posts automáticos do Instagram no carrossel (limite 3)
create table if not exists public.instagram_posts (
  id text primary key,
  permalink text not null,
  imagem text,
  legenda text,
  publicado_em timestamptz
);
alter table public.instagram_posts enable row level security;
drop policy if exists instagram_posts_leitura on public.instagram_posts;
create policy instagram_posts_leitura on public.instagram_posts
  for select using (true);
