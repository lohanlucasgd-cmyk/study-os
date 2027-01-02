# Blackcat — instruções do projeto (para continuar o desenvolvimento)

App de estudos do Lucas (antes "Study OS", agora **Blackcat**). PWA em
HTML/CSS/JS puros, sem build, multiusuário com Supabase Auth + sync por conta.

- **Site no ar:** https://lohanlucasgd-cmyk.github.io/study-os/
- **Repo:** GitHub `lohanlucasgd-cmyk/study-os` (público), GitHub Pages na raiz da branch `main`
- **Supabase:** projeto existente ref `xbaegfhhhhgvhjqswtyn` (NÃO criar outro)
- **Estado em 01/01/2027:** SW `blackcat-v31`, link de teste `?v=31`.
  Todas as contas/dados foram apagados a pedido do Lucas nesse dia — banco zerado,
  todo mundo se registra de novo.

## Arquivos

- `index.html` — o app inteiro: telas (Home, Schedule, Tasks, Grades, Settings),
  login, registro, completar cadastro, sincronização, IndexedDB local
- `i18n.js` — tradução PT→EN/ES (ver seção Tradução)
- `config.js` — só URL + chave **anon** do Supabase (pública por design).
  NUNCA colocar service_role ou qualquer segredo no front-end
- `sw.js` — service worker, rede primeiro (cache só offline).
  **A cada mudança, subir a versão** (`blackcat-vNN`) senão o Lucas vê a tela antiga
- `manifest.webmanifest`, `icons/` — PWA (ícones PNG nunca subiram pelo conector;
  arrastar manualmente pelo GitHub se for mexer nisso)
- `privacidade.html` — política de privacidade (exigida pelo Google OAuth)
- `supabase-multiuser.sql` — schema completo atual (tabelas, RLS, RPCs, triggers)
- `migracao-dono.sql` — obsoleto (dados antigos foram apagados em 01/01/2027)
- `CNAME.example` — domínio próprio no futuro (blackcat.com está ocupado, nada comprado)

## Como publicar uma mudança

1. Editar os arquivos locais.
2. Subir a versão do `sw.js` (`blackcat-v31` → `v32`...).
3. Push dos arquivos alterados para a raiz do repo `study-os`.
4. Esperar o GitHub Pages atualizar (1–2 min) e **confirmar ao vivo** abrindo
   `https://lohanlucasgd-cmyk.github.io/study-os/?v=NN` — nunca dizer "tá no ar"
   só pelo upload; o Lucas já pegou tela antiga várias vezes por cache.
5. Mandar o link com `?v=NN` novo para ele testar. Se vier tela antiga: Ctrl+Shift+R.

## Banco (Supabase)

Schema em `supabase-multiuser.sql`. Resumo:

- `public.user_items` — dados de cada usuário (sync por item), RLS só do dono
  (`user_id = auth.uid()`); RPC `sync_items_user` ignora user_id vindo do cliente
- `public.usernames` — `username` PK com check `^[a-z0-9]{4,12}$`, `user_id` unique
  FK `auth.users`, `email`. RLS ligado e **nenhuma policy** (sem leitura direta)
- RPCs security definer: `claim_username` (autenticado, reserva o username),
  `my_username` (autenticado), `resolve_username` (anon, resolve username→e-mail
  para o login; trade-off aceito: quem sabe o username descobre o e-mail, porque o
  Supabase Auth só autentica por e-mail/senha; a tabela não é listável)
- Trigger `limit_signups()` em `auth.users`: **limite de 50 contas**
- Auth: `mailer_autoconfirm=true` (sem confirmar e-mail), Site URL e Redirect URLs =
  `https://lohanlucasgd-cmyk.github.io/study-os/`
- **Google OAuth:** provedor habilitado no Supabase; app no Google Cloud publicado
  ("Em produção", Externo) com branding Blackcat, página inicial e privacidade
  apontando para o GitHub Pages, domínio autorizado `lohanlucasgd-cmyk.github.io`.
  Qualquer pessoa entra com Google.

Para rodar SQL: SQL Editor do Supabase, ou Management API com token de acesso
(guardar o token fora do chat/repo; nunca colar em texto puro).

## Regras do produto (pedidos do Lucas — não regredir)

### Conta e cadastro
- Login com **usuário OU e-mail + senha**, ou Google
- Registro pede: nome, **usuário**, **e-mail**, **senha + confirmar**, escola,
  ano escolar, bimestre ou trimestre, média mínima, matérias (pré-definidas marcáveis)
- **Username:** único por pessoa, 4–12 caracteres, só letras minúsculas e números.
  O campo **bloqueia a digitação** de maiúscula/espaço/símbolo em tempo real
  (inclusive colar), com `autocapitalize="none"`/`autocorrect="off"`
- **Senha:** "Precisa ter 6 caracteres, um número e uma letra maiúscula."
  (texto exato, sem "pelo menos 1")
- Quem entra com **Google** (ou conta sem perfil completo) cai em
  **"Complete seu cadastro"**: mesmos campos, e-mail preenchido e bloqueado,
  **com Senha + Confirmar** — ao salvar, a senha é definida na conta
  (`PUT /auth/v1/user`) para entrar depois sem Google. Só entra no app depois de salvar
- Setinha de voltar do Chrome funciona entre login e registro (history `#login`/`#register`)
- Sessão de conta apagada/expirada: limpa sessão + dados locais da conta e cai no
  login com mensagem, sem travar. Offline mantém a sessão
- Ao sair, dados locais da conta são apagados do aparelho

### Visual
- Login/cadastro: painel esquerdo minimalista/futurista escuro com luzes cinza suaves
  em movimento (orbs com blur), **sem degradê branco, sem texto "Blackcat" atrás,
  sem vão/margem à esquerda** (a sidebar do app fica escondida nas telas de auth:
  `body:has(.auth) nav{display:none}`)
- App escuro premium preto/grafite/branco

### Tradução (i18n.js)
- **Inglês é o padrão para todo mundo.** Seletor de idioma **só em Settings**
  (English/Português/Español) — nunca botões no topo/login
- Escolha salva no aparelho (`localStorage blackcat-lang`) e na conta (`S.user.lang`,
  sincroniza); ao entrar, aplica o idioma da conta
- O código-fonte é em PT; `i18n.js` traduz via dicionário + padrões regex com
  MutationObserver. **Cuidado com loop:** só escrever texto se mudar, ignorar
  script/style/textarea, desconectar o observer durante a tradução — entradas
  identidade ("English"→"English") já travaram a página uma vez ("Page Unresponsive")
- Todo texto novo precisa entrar no dicionário EN e ES, incluindo erros,
  placeholders e aria-labels. Saudação nunca pode mostrar "undefined"

## Testar antes de entregar

1. Sem sessão → login em inglês
2. Criar conta → setinha do Chrome volta ao login; username com maiúscula não digita
3. Sair e entrar só com usuário + senha
4. Entrar com Google sem cadastro → "Complete seu cadastro" pedindo senha;
   salvar, sair, entrar com usuário + senha criada
5. Home/Settings nos 3 idiomas sem travar e sem texto em PT sobrando no EN
6. Confirmar tudo no site ao vivo com `?v=NN` novo, logado e deslogado

## Segurança

- Senhas só no Supabase Auth; o site nunca guarda senha
- Chave anon é pública; quem protege é o RLS
- Nunca repetir/registrar tokens ou segredos em chat, repo ou arquivos
