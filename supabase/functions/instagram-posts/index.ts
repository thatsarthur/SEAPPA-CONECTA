// SEAPPA Conecta — busca os posts recentes dos perfis e guarda os 3 últimos.
// Segredos no Supabase (Edge Functions > Secrets), nunca no código:
//   INSTAGRAM_TOKEN (token de longa duração da conta profissional)
//   INSTAGRAM_IDS   (ids das contas @seappa_goiana e @clinica_veterinariagoiana, separados por vírgula)
import { createClient } from 'jsr:@supabase/supabase-js@2';

Deno.serve(async () => {
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  const token = Deno.env.get('INSTAGRAM_TOKEN')!;
  const ids = (Deno.env.get('INSTAGRAM_IDS') || '').split(',').map(s => s.trim()).filter(Boolean);
  const posts: unknown[] = [];
  for (const id of ids) {
    const r = await fetch(
      `https://graph.facebook.com/v21.0/${id}/media?fields=id,caption,media_type,media_url,permalink,timestamp&limit=5&access_token=${token}`);
    const dados = await r.json();
    for (const p of dados.data ?? []) posts.push(p);
  }
  posts.sort((a: any, b: any) => String(b.timestamp).localeCompare(String(a.timestamp)));
  const ultimos = posts.slice(0, 3); // limite de 3: o novo substitui o mais antigo
  await db.from('instagram_posts').delete().neq('id', '');
  await db.from('instagram_posts').insert(ultimos.map((p: any) => ({
    id: p.id, permalink: p.permalink, imagem: p.media_url,
    legenda: (p.caption || '').slice(0, 200), publicado_em: p.timestamp,
  })));
  return Response.json({ posts: ultimos.length });
});
