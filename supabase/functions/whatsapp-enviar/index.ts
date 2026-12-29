// SEAPPA Conecta — envia os alertas da fila pelo WhatsApp oficial (Meta Cloud API)
// Segredos ficam no Supabase (Edge Functions > Secrets), nunca no código:
//   WHATSAPP_TOKEN, WHATSAPP_PHONE_ID
import { createClient } from 'jsr:@supabase/supabase-js@2';

Deno.serve(async () => {
  const db = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  );
  const token = Deno.env.get('WHATSAPP_TOKEN')!;
  const phoneId = Deno.env.get('WHATSAPP_PHONE_ID')!;

  const { data: fila } = await db.from('whatsapp_fila')
    .select('*').eq('enviado', false).order('id').limit(20);
  let enviados = 0;
  for (const aviso of fila ?? []) {
    const numero = '55' + String(aviso.telefone).replace(/\D/g, '');
    const r = await fetch(`https://graph.facebook.com/v21.0/${phoneId}/messages`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        messaging_product: 'whatsapp', to: numero, type: 'text',
        text: { body: aviso.mensagem },
      }),
    });
    if (r.ok) {
      await db.from('whatsapp_fila')
        .update({ enviado: true, enviado_em: new Date().toISOString() })
        .eq('id', aviso.id);
      enviados++;
    }
  }
  return Response.json({ enviados });
});
