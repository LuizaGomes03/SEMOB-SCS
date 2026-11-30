import jwt, { SignOptions } from "jsonwebtoken";
import bcrypt from "bcryptjs";
import Usuario, { Perfil } from "../models/Usuario";
import { ErroHttp } from "../utils/datas";

// O que o resto da API sabe sobre quem está logado. Vem de dentro do token,
// sem consultar o banco a cada requisição.
export interface UsuarioLogado {
  id: string;
  nome: string;
  email: string;
  perfil: Perfil;
}

// Lido na hora de usar, não no import: o dotenv só preenche process.env quando
// server.ts roda, e os testes trocam o segredo entre um caso e outro.
function segredo() {
  const valor = process.env.JWT_SECRET;
  if (!valor) {
    throw new Error("JWT_SECRET não definido no .env");
  }
  return valor;
}

export function gerarToken(usuario: UsuarioLogado) {
  const { id, nome, email, perfil } = usuario;
  // "sub" (subject) é o campo padrão do JWT para dizer de quem é o token.
  // O payload é só codificado em base64, não criptografado: qualquer um que tenha o
  // token consegue ler. Por isso vai nome/e-mail/perfil, nunca a senha.
  return jwt.sign({ nome, email, perfil }, segredo(), {
    subject: id,
    // O tipo do jsonwebtoken só aceita formatos como "8h" ou "30m"; o .env é texto livre.
    expiresIn: (process.env.JWT_EXPIRES_IN || "8h") as SignOptions["expiresIn"],
  });
}

export function verificarToken(token: string): UsuarioLogado {
  try {
    // verify confere a assinatura (feita com o segredo) e a validade. Se alguém
    // mudar uma letra do payload, a assinatura deixa de bater e o token é recusado.
    // algorithms fixo impede um token que diga usar outro algoritmo de ser aceito.
    const payload = jwt.verify(token, segredo(), { algorithms: ["HS256"] }) as jwt.JwtPayload;
    return {
      id: payload.sub as string,
      nome: payload.nome,
      email: payload.email,
      perfil: payload.perfil,
    };
  } catch (err) {
    if (err instanceof jwt.TokenExpiredError) {
      throw new ErroHttp(401, "Sessão expirada. Faça login novamente.");
    }
    // Falta de JWT_SECRET é erro de configuração do servidor, não do token: vira 500.
    if (!(err instanceof jwt.JsonWebTokenError)) throw err;
    throw new ErroHttp(401, "Token inválido.");
  }
}

// Hash de uma senha qualquer, com o mesmo custo dos hashes reais. Gerado uma vez só
// (na primeira vez que alguém tenta um e-mail que não existe) e reaproveitado.
let hashFalso: Promise<string> | undefined;

export async function login(email: string, senha: string) {
  const usuario = await Usuario.findOne({ email: email.trim().toLowerCase() }).select("+senhaHash");

  // Comparar com bcrypt leva ~100 ms de propósito (é o que torna caro adivinhar senhas).
  // Se o e-mail não existe e a função respondesse na hora, dava para descobrir pelo
  // tempo de resposta quais e-mails estão cadastrados. Com o hash falso, os dois
  // caminhos demoram o mesmo.
  hashFalso ??= bcrypt.hash("senha-que-ninguem-usa", 10);
  const hash = usuario ? usuario.senhaHash : await hashFalso;
  const senhaCerta = await bcrypt.compare(senha, hash);

  // A mesma mensagem nos dois casos, pelo mesmo motivo: não contar se o e-mail existe.
  if (!usuario || !senhaCerta) {
    throw new ErroHttp(401, "E-mail ou senha inválidos.");
  }

  // Monta o objeto à mão em vez de devolver o documento: assim o hash, que veio
  // na consulta por causa do "+senhaHash", fica de fora com certeza.
  const dados: UsuarioLogado = {
    id: usuario.id,
    nome: usuario.nome,
    email: usuario.email,
    perfil: usuario.perfil,
  };
  return { token: gerarToken(dados), usuario: dados };
}
