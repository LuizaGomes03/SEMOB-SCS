import { describe, it, mock, beforeEach, afterEach } from "node:test";
import assert from "node:assert/strict";
import jwt from "jsonwebtoken";
import bcrypt from "bcryptjs";
import Usuario from "../src/models/Usuario";
import { gerarToken, verificarToken, login, UsuarioLogado } from "../src/services/auth.service";
import { autenticar } from "../src/middlewares/autenticar";
import { ErroHttp } from "../src/utils/datas";

// Os testes não usam o MongoDB: o findOne do modelo é substituído por uma resposta
// fixa. O segredo é definido aqui, já que o service lê JWT_SECRET na hora de usar.
const SEGREDO = "segredo-so-dos-testes";

const luiza: UsuarioLogado = {
  id: "665f1c2e8b3a4d0012345678",
  nome: "Luiza Gomes",
  email: "luiza.gomes@semob.saocaetanodosul.sp.gov.br",
  perfil: "gestor",
};

// Hash real (custo baixo só para o teste ser rápido): o login chama o bcrypt de verdade.
const SENHA = "senha-certa";
const senhaHash = bcrypt.hashSync(SENHA, 4);

// O service faz Usuario.findOne(filtro).select("+senhaHash"), então o mock devolve
// um objeto com select(), que por sua vez devolve o documento (ou null).
function simularBanco(documento: object | null) {
  return mock.method(Usuario, "findOne", () => ({ select: async () => documento }) as any);
}

async function erroDe(promessa: Promise<unknown> | (() => unknown)): Promise<ErroHttp> {
  try {
    await (typeof promessa === "function" ? promessa() : promessa);
  } catch (e) {
    assert.ok(e instanceof ErroHttp, "deveria lançar ErroHttp");
    return e;
  }
  assert.fail("deveria ter lançado erro");
}

beforeEach(() => {
  process.env.JWT_SECRET = SEGREDO;
  delete process.env.JWT_EXPIRES_IN;
});

afterEach(() => mock.restoreAll());

describe("Cenário: Token de login", () => {
  it("o token gerado volta com o mesmo usuário", () => {
    assert.deepEqual(verificarToken(gerarToken(luiza)), luiza);
  });

  it("recusa token assinado com outro segredo", async () => {
    const falsificado = jwt.sign({ nome: "x", email: "x", perfil: "gestor" }, "outro-segredo", { subject: luiza.id });

    const erro = await erroDe(() => verificarToken(falsificado));
    assert.equal(erro.status, 401);
    assert.equal(erro.message, "Token inválido.");
  });

  it("recusa token alterado depois de assinado", async () => {
    // Troca o perfil no payload e mantém a assinatura original: ela deixa de bater.
    const [cabecalho, , assinatura] = gerarToken({ ...luiza, perfil: "fiscal" }).split(".");
    const payload = Buffer.from(JSON.stringify({ ...luiza, perfil: "gestor", sub: luiza.id })).toString("base64url");

    const erro = await erroDe(() => verificarToken(`${cabecalho}.${payload}.${assinatura}`));
    assert.equal(erro.status, 401);
    assert.equal(erro.message, "Token inválido.");
  });

  it("token vencido pede login de novo", async () => {
    // exp no passado: o jsonwebtoken considera o token vencido.
    const vencido = jwt.sign({ nome: luiza.nome, exp: Math.floor(Date.now() / 1000) - 60 }, SEGREDO, { subject: luiza.id });

    const erro = await erroDe(() => verificarToken(vencido));
    assert.equal(erro.status, 401);
    assert.equal(erro.message, "Sessão expirada. Faça login novamente.");
  });
});

describe("Cenário: Middleware autenticar", () => {
  // Simula a requisição do Express: só o cabeçalho importa para o middleware.
  const chamar = (authorization?: string) => {
    const req = { headers: { authorization } } as any;
    const next = mock.fn();
    autenticar(req, {} as any, next);
    return { req, erro: next.mock.calls[0].arguments[0] as ErroHttp | undefined };
  };

  it("sem cabeçalho Authorization, responde 401", () => {
    const { erro } = chamar();
    assert.ok(erro instanceof ErroHttp);
    assert.equal(erro.status, 401);
    assert.equal(erro.message, "Faça login para acessar.");
  });

  it("sem o prefixo Bearer, responde 401", () => {
    const { erro } = chamar(gerarToken(luiza));
    assert.ok(erro instanceof ErroHttp);
    assert.equal(erro.status, 401);
    assert.equal(erro.message, "Faça login para acessar.");
  });

  it("com token válido, segue em frente e preenche req.usuario", () => {
    const { req, erro } = chamar(`Bearer ${gerarToken(luiza)}`);
    assert.equal(erro, undefined);
    assert.deepEqual(req.usuario, luiza);
  });
});

describe("Cenário: Login com e-mail e senha", () => {
  const documento = { ...luiza, senhaHash };

  it("com a senha certa, devolve o token e o usuário sem o hash", async () => {
    simularBanco(documento);

    const r = await login(luiza.email, SENHA);

    assert.deepEqual(r.usuario, luiza);
    assert.equal("senhaHash" in r.usuario, false);
    assert.deepEqual(verificarToken(r.token), luiza);
  });

  it("procura o e-mail em minúsculas e sem espaços", async () => {
    const findOne = simularBanco(documento);

    await login("  Luiza.Gomes@SEMOB.saocaetanodosul.sp.gov.br ", SENHA);

    assert.deepEqual(findOne.mock.calls[0].arguments[0], { email: luiza.email });
  });

  it("senha errada e e-mail inexistente dão o mesmo erro", async () => {
    simularBanco(documento);
    const senhaErrada = await erroDe(login(luiza.email, "senha-errada"));

    mock.restoreAll();
    simularBanco(null);
    const emailInexistente = await erroDe(login("ninguem@semob.saocaetanodosul.sp.gov.br", SENHA));

    assert.equal(senhaErrada.status, 401);
    assert.equal(senhaErrada.message, "E-mail ou senha inválidos.");
    assert.deepEqual(
      { status: emailInexistente.status, message: emailInexistente.message },
      { status: senhaErrada.status, message: senhaErrada.message },
    );
  });
});
