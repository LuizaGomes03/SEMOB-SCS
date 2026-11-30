# Dashboard de Operação de Transporte — SEMOB-SCS

Dashboard da operação do transporte público municipal para a SEMOB-SCS (Secretaria de Mobilidade Urbana de São Caetano do Sul). Projeto Integrador TTI206 do Instituto Mauá de Tecnologia.

O sistema usa os dados reais de operação, passageiros e financeiro enviados pela SEMOB, guardados no MongoDB Atlas.

## Equipe

| Nome | Papel |
| --- | --- |
| Arthur Romanin | Banco de dados, integração e back-end |
| Luiza Gomes | Front-end e design |
| Vitória Dantas | Scrum Master e testes |

## Stack

- **Back-end:** Node.js, Express, TypeScript e Mongoose (MongoDB Atlas), com autenticação JWT.
- **Front-end:** Flutter (app oficial).

## Estrutura

```
SEMOB-SCS/
├── backend/    API (Node.js + Express + TypeScript)
└── frontend/   App Flutter
```

Dentro de `frontend/` ainda existe um app React/Vite antigo (`src/`, `index.html`, `package.json`, `vite.config.js`). Ele não é o app oficial e não é usado.

## Back-end

```bash
cd backend
npm install
cp .env.example .env
```

Preencha o `.env`:

| Variável | Para que serve |
| --- | --- |
| `PORT` | Porta da API. Padrão: `3000`. |
| `MONGO_URI` | Endereço do MongoDB Atlas. É passado dentro do grupo; não vai para o repositório. |
| `MONGO_DNS_SERVERS` | Servidores DNS usados para achar o Atlas. Padrão: `1.1.1.1,8.8.8.8`. |
| `JWT_SECRET` | Segredo que assina os tokens de login. Gere um valor com o comando abaixo. |
| `JWT_EXPIRES_IN` | Validade do token. Padrão: `8h`. |
| `SEED_SENHA` | Senha dos usuários criados pelo seed. Só é necessária para quem for rodar o seed. |

Para gerar o `JWT_SECRET`:

```bash
node -e "console.log(require('crypto').randomBytes(64).toString('hex'))"
```

Rode a API em modo de desenvolvimento (reinicia a cada alteração):

```bash
npm run dev
```

A API sobe em `http://localhost:3000`. Para conferir: `http://localhost:3000/health`.

Outros scripts:

| Comando | O que faz |
| --- | --- |
| `npm test` | Roda os testes (não usam o banco). |
| `npm run build` | Compila o TypeScript para `dist/`. |
| `npm start` | Roda a versão compilada (`dist/server.js`). Exige o `build` antes. |
| `npm run seed:usuarios` | Cria ou atualiza os usuários de login, com a senha de `SEED_SENHA`. |

O seed já foi rodado no Atlas do grupo. Só é preciso rodar de novo para recriar os usuários ou trocar a senha.

## Front-end

Com o back-end já rodando:

```bash
cd frontend
flutter pub get
flutter run
```

Para escolher a plataforma: `flutter run -d chrome` ou `flutter run -d windows`.

O app usa a API em `http://localhost:3000/api`. Para usar outro endereço:

```bash
flutter run --dart-define=API_URL=http://outro-endereco:3000/api
```

No emulador Android, `localhost` aponta para o próprio emulador. Para chegar ao computador, use `--dart-define=API_URL=http://10.0.2.2:3000/api`.

## Login

Todas as rotas da API exigem o cabeçalho `Authorization: Bearer <token>`, menos `/health` e `/api/auth/login`. O token vale 8 horas; depois disso, o app volta para a tela de login.

Usuários de demonstração (também disponíveis nos atalhos da tela de login):

| E-mail | Perfil |
| --- | --- |
| `luiza.gomes@semob.saocaetanodosul.sp.gov.br` | gestor |
| `fiscal.transporte@semob.saocaetanodosul.sp.gov.br` | fiscal |

A senha é a definida no seed (`semob2026` na apresentação). Os dois perfis têm o mesmo acesso.

## Rotas da API

As datas usam o formato `AAAA-MM-DD`. Sem `dataInicio` e `dataFim`, o período vai do início dos dados até hoje.

As rotas marcadas com **dias** aceitam o filtro opcional `?dias=util|sexta|sabado|domingo_feriado`, para considerar só um tipo de dia. Sem ele, entra o período inteiro.

| Método | Caminho | Descrição |
| --- | --- | --- |
| GET | `/health` | Confere se a API está no ar. Aberta. |
| POST | `/api/auth/login` | Recebe `{ email, senha }` e devolve `{ token, usuario }`. Aberta. |
| GET | `/api/auth/me` | Devolve o usuário dono do token. |
| GET | `/api/operacao/ultima-data` | Último dia com dados de operação e o último dia de cada fonte. |
| GET | `/api/operacao/indicadores` | Indicadores do período, comparados com o período `anterior`, `semana_anterior` ou `mes_anterior`. **dias** |
| GET | `/api/operacao/relatorio` | Série agrupada por dia, semana ou mês. Com `linha`, passageiros e créditos vêm `null`. **dias** |
| GET | `/api/operacao` | Lista por linha, com busca, ordenação e paginação. **dias** |
| GET | `/api/operacao/por-linha` | Totais de todas as linhas, inclusive as que não rodaram no período. **dias** |
| GET | `/api/operacao/por-hora` | Viagens e falhas em cada uma das 24 horas. Aceita `linha`. **dias** |
| GET | `/api/operacao/cumprimento` | Cumprimento das viagens por turno (manhã, tarde e noite) e no total. **dias** |
| GET | `/api/operacao/saldo` | Saldo de créditos no período (inicial, final e transferidos). |
| GET | `/api/anomalias` | Viagens não cumpridas, com filtro por `tipo` e `linha`, e paginação. **dias** |
| GET | `/api/feriados` | Feriados usados para classificar os tipos de dia. |

## Observações sobre os dados

- O período disponível depende do que está no banco. A última data aparece no app ou em `/api/operacao/ultima-data`.
- Os dados de passageiros só existem a partir de 15/07/2026.
- As viagens não cumpridas são somente leitura: vêm dos relatórios enviados pela SEMOB.

## Deploy

Não há deploy. A apresentação roda localmente nas máquinas do grupo.
