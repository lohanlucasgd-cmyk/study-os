# STUDY OS — multiusuário (até 3 contas)

App de estudos (notas, tarefas, agenda) em HTML/CSS/JS puros, sem build.
Cada pessoa tem conta própria (e-mail e senha via Supabase Auth) e só vê os
próprios dados. Funciona offline depois do primeiro login e sincroniza
sozinho quando a internet volta.

## Arquivos

- `index.html` — o app inteiro (telas, login, cadastro, sincronização)
- `config.js` — só a URL e a chave anon do Supabase (nenhum segredo)
- `sw.js` / `manifest.webmanifest` / `icons/` — PWA instalável e offline
- `supabase-multiuser.sql` — tabelas, RLS, RPC de sync e limite de 3 contas
- `migracao-dono.sql` — copia os dados antigos do dono para a conta nova
- `CNAME.example` — exemplo para domínio próprio no futuro

## Configuração manual (uma vez só)

### Supabase (projeto `xbaegfhhhhgvhjqswtyn`)
1. **SQL Editor** → cole e rode `supabase-multiuser.sql`.
2. **Authentication → Sign In / Providers → Email**: deixe ativado e
   **desative "Confirm email"** (assim a conta já entra direto ao criar).
3. **Authentication → URL Configuration**:
   - Site URL: `https://lohanlucasgd-cmyk.github.io/study-os/`
   - Redirect URLs: adicione o mesmo endereço (para "esqueci minha senha").
4. Crie sua conta no site e rode `migracao-dono.sql` para trazer seus
   dados antigos (instruções dentro do arquivo).

### GitHub Pages
1. Suba estes arquivos para a raiz do repositório `study-os` (público).
   Inclua a pasta `icons/` (arraste pelo **Add file → Upload files**).
2. **Settings → Pages** → Source: *Deploy from a branch*, Branch: `main`,
   pasta `/(root)` → **Save**.
3. O site abre em `https://lohanlucasgd-cmyk.github.io/study-os/`.

## Como funciona a segurança

- Senhas ficam só no Supabase Auth; o site nunca guarda senha de ninguém.
- A chave anon em `config.js` é pública por design. Quem protege os dados
  é o RLS: cada linha de `user_items` só pode ser lida/gravada pelo dono
  (`user_id = auth.uid()`), e a RPC de sincronização ignora qualquer
  user_id vindo do cliente.
- O limite de 3 contas é um trigger no banco, não só uma trava no site.
- Ao sair, os dados locais da conta são apagados do aparelho.

## Testar

1. Abra o site → deve aparecer só a tela de login.
2. **Registrar-se** → crie a conta 1 (escolha trimestre ou bimestre,
   marque matérias) → o app abre já com suas matérias.
3. Lance uma nota, feche e reabra → continua logado, nota lá.
4. **Ajustes → Sair** → volta para o login, sem dados da conta 1.
5. Crie a conta 2 com outro e-mail → não pode ver nada da conta 1.
6. Tente criar a 4ª conta → o cadastro deve ser recusado.
7. Sem internet (modo avião), abra o app logado → funciona com os dados
   locais; ao voltar a internet, sincroniza.
