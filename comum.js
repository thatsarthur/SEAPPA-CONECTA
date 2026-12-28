// Preencha com Project Settings > API (use somente a chave anon/publishable)
const SUPABASE_URL = 'https://sudzkruktmppsofefrlh.supabase.co';
const SUPABASE_KEY = 'sb_publishable_uZIpLolJEe22hmXqX33L5g_roE-nNDJ';
const db = supabase.createClient(SUPABASE_URL, SUPABASE_KEY);

const $ = s => document.querySelector(s);
const app = $('#app');
const h = v => String(v ?? '').replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
const dig = v => String(v || '').replace(/\D/g, '');
const data = d => new Date(d).toLocaleString('pt-BR');
const STATUS = ['Recebida','Em análise','Em atendimento','Aguardando informações','Concluída','Indeferida'];

function cpfValido(v) {
  const c = dig(v);
  if (c.length !== 11 || /^(\d)\1+$/.test(c)) return false;
  return [9,10].every(n => {
    let s = 0;
    for (let i = 0; i < n; i++) s += c[i] * (n + 1 - i);
    return (s * 10) % 11 % 10 === +c[n];
  });
}
const campo = (nome, rotulo, extra = '') => `<label>${rotulo}<input name="${nome}" ${extra}></label>`;
function aviso(msg, erro = true) {
  const a = $('#aviso');
  a.textContent = msg;
  a.className = erro ? 'erro' : 'ok';
  a.scrollIntoView({ block: 'nearest' });
}
// Trava o botão durante o envio e mostra o erro, se houver
function aoEnviar(form, fn) {
  form.onsubmit = async e => {
    e.preventDefault();
    const b = form.querySelector('button');
    b.disabled = true;
    aviso('Aguarde…', false);
    try { await fn(Object.fromEntries(new FormData(form))); }
    catch (x) { aviso(x.message || 'Não foi possível concluir. Tente novamente.'); }
    b.disabled = false;
  };
}
async function q(p) { const { data, error } = await p; if (error) throw error; return data; }

function telaLogin(depois, permitirCadastro) {
  app.innerHTML = `<h1>Entrar</h1><form id="f">
    ${campo('cpf','CPF','required inputmode="numeric"')}
    ${campo('senha','Senha (mínimo 8 caracteres)','type="password" required minlength="8"')}
    ${permitirCadastro ? campo('nome','Nome completo (somente para criar conta)') + '<label class="linha"><input type="checkbox" name="novo">Criar minha conta</label>' : ''}
    <p id="aviso" role="alert"></p><button>Continuar</button></form>`;
  aoEnviar($('#f'), async d => {
    if (!cpfValido(d.cpf)) throw Error('CPF inválido.');
    if (d.novo && !d.nome.trim()) throw Error('Informe seu nome.');
    const cred = { email: dig(d.cpf) + '@cpf.seappa.invalid', password: d.senha };
    const { error } = d.novo
      ? await db.auth.signUp({ ...cred, options: { data: { nome: d.nome.trim() } } })
      : await db.auth.signInWithPassword(cred);
    if (error) throw Error(d.novo ? 'Não foi possível criar a conta. O CPF pode já estar cadastrado.' : 'CPF ou senha incorretos.');
    depois();
  });
}
