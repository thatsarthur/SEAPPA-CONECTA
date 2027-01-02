// Preencha com Project Settings > API (use somente a chave anon/publishable)
const SUPABASE_URL = 'https://sudzkruktmppsofefrlh.supabase.co';
const SUPABASE_KEY = 'sb_publishable_uZIpLolJEe22hmXqX33L5g_roE-nNDJ';
const manterConectado = localStorage.getItem('seappa-manter-conectado') !== '0';
const db = supabase.createClient(SUPABASE_URL, SUPABASE_KEY, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    storage: manterConectado ? localStorage : sessionStorage
  }
});

const RECAPTCHA_SITE_KEY = ''; // chave pública do reCAPTCHA (preencher após criar no Google)
const $ = s => document.querySelector(s);
async function tokenCaptcha() {
  if (!RECAPTCHA_SITE_KEY) return null;
  if (!window.grecaptcha) throw Error('Verificação de segurança carregando. Tente de novo em instantes.');
  const t = grecaptcha.getResponse();
  if (!t) throw Error('Confirme que você não é um robô.');
  return t;
}
function caixaCaptcha() {
  return RECAPTCHA_SITE_KEY
    ? '<div class="g-recaptcha" data-sitekey="' + RECAPTCHA_SITE_KEY + '"></div>' : '';
}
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
    const b = form.querySelector('button[type="submit"],button:not([type])');
    if (b) b.disabled = true;
    aviso('Aguarde…', false);
    try { await fn(Object.fromEntries(new FormData(form))); }
    catch (x) { aviso(x.message || 'Não foi possível concluir. Tente novamente.'); }
    if (b) b.disabled = false;
  };
}
async function q(p) { const { data, error } = await p; if (error) throw error; return data; }

function telaLogin(depois, modo) {
  // modo: 'cidadao' = área do cidadão | 'servidor' = área do servidor
  const servidor = modo === 'servidor';
  const titulo = servidor ? 'Área do servidor' : 'Área do cidadão';
  const sub = servidor
    ? 'Entre com seu CPF. Ainda não tem acesso? Solicite o cadastro de servidor abaixo — ele só é liberado após aprovação do administrador.'
    : 'Entre com seu CPF ou crie sua conta de cidadão para acompanhar suas solicitações.';
  app.innerHTML = `<h1>${titulo}</h1><p class="nota">${sub}</p><form id="f">
    ${campo('cpf','CPF','required inputmode="numeric" autocomplete="username"')}
    ${campo('senha','Senha (mínimo 8 caracteres)','type="password" required minlength="8" autocomplete="current-password"')}
    <label class="linha"><input type="checkbox" name="manter" id="manter" ${manterConectado ? 'checked' : ''}>Manter conectado neste aparelho</label>
    <label class="linha"><input type="checkbox" name="novo" id="novo">${servidor ? 'Solicitar cadastro de servidor' : 'Criar minha conta de cidadão'}</label>
    <fieldset id="cadastro" hidden>
      ${campo('nome','Nome completo','maxlength="120" autocomplete="name"')}
      ${servidor ? campo('matricula','Matrícula funcional','maxlength="30"') + `<label>Sua função na secretaria<select name="funcao" required>
           <option value="agronomo_caf">Engenheiro agrônomo — com cadastro do CAF</option>
           <option value="agronomo">Engenheiro agrônomo — sem CAF</option>
           <option value="ambiental">Engenheiro ambiental</option>
           <option value="pesca">Engenheiro de pesca / Diretor de pesca</option>
           <option value="diretor_agricultura">Diretor de agricultura</option>
           <option value="secretaria">Secretaria</option>
           <option value="secretario">Secretário</option>
         </select></label>` : ''}
    </fieldset>
    <p id="aviso" role="alert"></p>${caixaCaptcha()}<button id="btn">Entrar</button></form>
    <p class="nota"><label class="linha"><input type="checkbox" id="mostrar-senha">Mostrar senha</label></p>
    <p class="nota">Esqueceu a senha? <a href="https://wa.me/5581988940123?text=Ol%C3%A1!%20Esqueci%20a%20senha%20da%20minha%20conta%20no%20SEAPPA%20Conecta." target="_blank" rel="noopener">Fale com a SEAPPA no WhatsApp</a> para recuperar.</p>
    <p class="nota">${servidor
      ? 'É cidadão? <a href="index.html#/entrar">Acesse a área do cidadão</a>.'
      : 'É servidor da SEAPPA? <a href="admin.html">Acesse a área do servidor</a>.'}</p>`;
  const novo = $('#novo'), cadastro = $('#cadastro'), btn = $('#btn');
  const ms = document.getElementById('mostrar-senha');
  if (ms) ms.onchange = () => {
    document.querySelector('[name="senha"]').type = ms.checked ? 'text' : 'password';
  };
  const cpfSalvo = localStorage.getItem('seappa-cpf-salvo');
  if (cpfSalvo) document.querySelector('[name="cpf"]').value = cpfSalvo;
  novo.onchange = () => {
    cadastro.hidden = !novo.checked;
    btn.textContent = novo.checked
      ? (servidor ? 'Enviar solicitação de cadastro' : 'Criar conta')
      : 'Entrar';
    cadastro.querySelectorAll('input').forEach(i => i.required = novo.checked);
  };
  aoEnviar($('#f'), async d => {
    if (!cpfValido(d.cpf)) throw Error('CPF inválido.');
    localStorage.setItem('seappa-manter-conectado', d.manter ? '1' : '0');
    if (d.manter) localStorage.setItem('seappa-cpf-salvo', dig(d.cpf));
    else localStorage.removeItem('seappa-cpf-salvo');
    const cred = { email: dig(d.cpf) + '@cpf.seappa.invalid', password: d.senha };
    if (!d.novo) {
      const { error } = await db.auth.signInWithPassword({ ...cred, options: { captchaToken: await tokenCaptcha() } });
      if (error) {
        const m = (error.message || '').toLowerCase();
        if (m.includes('not confirmed'))
          throw Error('Sua conta foi criada, mas está aguardando confirmação. Avise o administrador para liberar seu acesso.');
        throw Error('CPF ou senha incorretos. Se ainda não tem conta, marque a opção de cadastro abaixo.');
      }
      return depois();
    }
    if (!d.nome || !d.nome.trim()) throw Error('Informe seu nome completo.');
    const { data, error } = await db.auth.signUp({
      ...cred,
      options: { data: {
        nome: d.nome.trim(),
        tipo_conta: servidor ? 'servidor' : 'cidadao',
        matricula: d.matricula || null,
        funcao: d.funcao || null
      } }
    });
    if (error) {
      const m = (error.message || '').toLowerCase();
      if (m.includes('already') || m.includes('registered')) {
        // Conta já existe (ex.: criada numa tentativa anterior): tenta entrar direto.
        const { error: eLogin } = await db.auth.signInWithPassword(cred);
        if (!eLogin) return depois();
        const ml = (eLogin.message || '').toLowerCase();
        if (ml.includes('not confirmed'))
          throw Error('Este CPF já tem conta criada, aguardando confirmação do administrador. Não precisa cadastrar de novo.');
        throw Error('Este CPF já está cadastrado. Desmarque a opção de cadastro e entre com sua senha.');
      }
      throw Error('Não foi possível criar a conta agora. Tente novamente em instantes.');
    }
    // Com confirmação de e-mail ligada, o Supabase devolve usuário sem sessão e sem identidades.
    if (data.user && Array.isArray(data.user.identities) && data.user.identities.length === 0)
      throw Error('Este CPF já está cadastrado. Desmarque a opção de cadastro e entre com sua senha.');
    if (servidor) {
      // Registra o pedido de acesso; o papel continua cidadão até o administrador aprovar.
      if (data.session) {
        const { error: e2 } = await db.rpc('solicitar_acesso_servidor', {
          p_nome: d.nome.trim(), p_matricula: d.matricula || null,
          p_cargo: d.funcao || null, p_setor: null
        });
        if (e2) throw Error('Conta criada, mas o pedido de acesso não foi registrado. Avise o administrador.');
      }
      app.innerHTML = `<h1>Solicitação enviada</h1>
        <p>Seu cadastro de servidor foi registrado e está <b>aguardando aprovação</b> do administrador.
        Depois de aprovado, entre aqui com seu CPF e senha para acessar o painel.</p>
        <p><a href="index.html">Voltar ao portal</a></p>`;
      return;
    }
    if (!data.session) {
      app.innerHTML = `<h1>Conta criada</h1><p>Agora entre com seu CPF e senha.</p>
        <p><a href="index.html#/entrar">Ir para a área do cidadão</a></p>`;
      return;
    }
    depois();
  });
}

// Origem do toque: ondinha onde o dedo encosta
document.addEventListener('pointerdown', e => {
  const alvo = e.target.closest('button, .atalhos a, .card-acessado');
  if (!alvo) return;
  const r = alvo.getBoundingClientRect();
  const o = document.createElement('span');
  o.className = 'ondinha';
  const tam = Math.max(r.width, r.height) * 2;
  o.style.width = o.style.height = tam + 'px';
  o.style.left = (e.clientX - r.left) + 'px';
  o.style.top = (e.clientY - r.top) + 'px';
  alvo.appendChild(o);
  setTimeout(() => o.remove(), 600);
});
