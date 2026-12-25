# gradesunivasf

**Site:** https://lincolnarthur.github.io/gradesunivasf/

Montador de grade e acompanhamento das engenharias da UNIVASF em Juazeiro: Computação (PPC IV e PPC III), Civil, Elétrica, Mecânica, Produção (PPC 2012 e 2024) e Agrícola e Ambiental.
**Site não oficial, sem vínculo com a UNIVASF.** Inspirado por Daniel e Maic.

## Arquivos

| Caminho | O que é |
| --- | --- |
| `index.html`, `termos.html`, `privacidade.html` | O site pronto, publicado pelo GitHub Pages. **Gerados pelo `build.py`: não edite à mão.** |
| `src/template.html` | Página, estilos e todo o JavaScript (montador, leitura de PDF/planilha, avaliações). |
| `src/p1.txt`, `src/e1.txt`, `src/e2.txt`, `src/e3.json` | Dados do PPC: disciplinas, pré-requisitos e ementas. |
| `src/cursos/` | Dados dos outros cursos (`<curso>.json`), a lista de cursos e o `carregador.js`, que escolhe o curso antes do site abrir. |
| `src/identidade.js` | Ícone e cor de cada curso. |
| `cursos/` | Um `.js` por curso, baixado só quando a pessoa escolhe aquele curso. **Também gerado pelo `build.py`.** |
| `src/codes.json` | Códigos do SIGAA → nome da disciplina. |
| `src/profs.json` | Nomes completos dos professores e áreas (para completar nomes abreviados nas ofertas). |
| `src/legal/` | Texto dos Termos de Uso e da Política de Privacidade. |
| `src/config.json` | URL e chave **pública** do Supabase. |
| `supabase/1_zerar.sql` | Apaga tudo do banco (só para recomeçar do zero). |
| `supabase/2_schema.sql` | Cria o banco das avaliações. Pode rodar de novo por cima. |
| `supabase/3_definir_codigo.sql` | Define ou troca o código de convite (troque o texto antes de rodar). |

## Como mudar o site

1. Edite os arquivos em `src/`.
2. Rode `python3 build.py` (Python 3, sem bibliotecas extras).
3. Faça commit e push: o GitHub Pages publica sozinho em 1 ou 2 minutos.

## Integração com outros sites

Botão pronto para o Cursos UNIVASF (manda o JSON salvo lá, sem converter): [`integracao/README.md`](integracao/README.md).

Também aceita as disciplinas cursadas pelo endereço:
`https://lincolnarthur.github.io/gradesunivasf/?cursadas=CDI-I,GA,MATM0120`
(siglas do PPC ou códigos do SIGAA, separados por vírgula).

Para abrir direto em um curso: `?curso=N`, com o id do curso no Cursos UNIVASF (1 a 6 e 9) ou o nome do arquivo em `cursos/` (`?curso=civil`).

## Créditos

Inspirado no [Cursos UNIVASF](https://univasf-courses.netlify.app/course/9), de Daniel e Maic, e nos dados do [PPC do CECOMP](https://cecomp.univasf.edu.br/index.php/projeto-pedagogico-ppc/). Produzido com auxílio de Inteligência Artificial.

Responsável: Arthur Lincoln Pinheiro Herculino Almeida · arthur.lincoln0904@gmail.com

## Segurança

A chave **publishable/anon** do Supabase vai no `index.html`: ela é pública por natureza, e quem protege os dados são as regras do banco (RLS).
**Nunca** coloque neste repositório a chave **service_role/secret**, a senha do banco ou o *Client Secret* do Google.

## Configuração (uma vez só)

### 1. Banco
Supabase → **SQL Editor** → New query → colar `supabase/2_schema.sql` → **Run**. Depois, numa consulta nova, `supabase/3_definir_codigo.sql` com o seu código (não salve essa consulta).

### 2. Só @discente pode criar conta (recomendado)
Supabase → **Authentication → Hooks** → *Before User Created* → tipo **Postgres** → função `public.hook_so_discente` → salvar.

### 3. Login com Google
1. Em <https://console.cloud.google.com>, crie o projeto `gradesunivasf`.
2. **Google Auth Platform → Branding**: nome `gradesunivasf`, e-mail de suporte, página inicial `https://lincolnarthur.github.io/gradesunivasf/`, política de privacidade `https://lincolnarthur.github.io/gradesunivasf/privacidade.html`, termos `https://lincolnarthur.github.io/gradesunivasf/termos.html`. Em *Authorized domains*, adicione `<ID-DO-PROJETO>.supabase.co` e `lincolnarthur.github.io`.
3. **Audience**: *External*. Clique em **Publish app** (o site só pede nome e e-mail, que não exigem verificação).
4. **Data Access**: deixe só `openid`, `.../auth/userinfo.email` e `.../auth/userinfo.profile`.
5. **Clients → Create client → Web application**:
   - *Authorized JavaScript origins*: `https://lincolnarthur.github.io`
   - *Authorized redirect URIs*: a URL que o Supabase mostra em Authentication → Sign In / Providers → Google (formato `https://<ID-DO-PROJETO>.supabase.co/auth/v1/callback`)
   - Copie o **Client ID** e o **Client Secret**.
6. Supabase → **Authentication → Sign In / Providers → Google**: ative e cole o Client ID e o Client Secret. O Secret fica **só aqui**.
7. Supabase → **Authentication → URL Configuration**:
   - *Site URL*: `https://lincolnarthur.github.io/gradesunivasf/`
   - *Redirect URLs*: `https://lincolnarthur.github.io/gradesunivasf/**`

### 4. Pedidos de retirada (professores)
SQL Editor: `insert into public.retirados(nome) values ('Nome Completo');`

### 5. Professor novo
SQL Editor: `insert into public.professores(nome) values ('Nome Completo');`

## Observações
- No plano gratuito, o Supabase **pausa o projeto após 1 semana sem uso**. Nesse caso o site continua funcionando e mostra as últimas notas guardadas no aparelho; para voltar, entre no painel e clique em *Resume project*.
- Se a UNIVASF bloquear o login de apps externos nas contas @discente, a alternativa é o login por código no e-mail (precisa de um serviço de e-mail próprio no Supabase).
