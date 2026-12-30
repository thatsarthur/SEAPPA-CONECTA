// Verifica o reCAPTCHA no servidor antes de registrar a solicitação.
// Segredos (Supabase > Edge Functions > Secrets): RECAPTCHA_SECRET
// Nunca coloque a chave secreta no código, no chat ou no GitHub.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const { p, captcha } = await req.json();
    const secret = Deno.env.get("RECAPTCHA_SECRET");
    if (!secret) throw new Error("RECAPTCHA_SECRET não configurado");
    const v = await fetch("https://www.google.com/recaptcha/api/siteverify", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ secret, response: captcha || "" }),
    }).then((r) => r.json());
    if (!v.success) {
      return new Response(JSON.stringify({ error: "Verificação de robô falhou." }),
        { status: 403, headers: { ...cors, "Content-Type": "application/json" } });
    }
    const url = Deno.env.get("SUPABASE_URL")!;
    const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
    const r = await fetch(`${url}/rest/v1/rpc/registrar`, {
      method: "POST",
      headers: { apikey: anon, Authorization: `Bearer ${anon}`, "Content-Type": "application/json" },
      body: JSON.stringify({ p }),
    });
    return new Response(await r.text(),
      { status: r.status, headers: { ...cors, "Content-Type": "application/json" } });
  } catch (e) {
    return new Response(JSON.stringify({ error: String(e) }),
      { status: 500, headers: { ...cors, "Content-Type": "application/json" } });
  }
});
