import { Request, Response, NextFunction } from "express";
import { verificarToken, UsuarioLogado } from "../services/auth.service";
import { ErroHttp } from "../utils/datas";

// Ensina ao TypeScript que o Request do Express pode ter "usuario". Sem isso,
// req.usuario daria erro de tipo em todo controller que quisesse usá-lo.
declare global {
  namespace Express {
    interface Request {
      usuario?: UsuarioLogado;
    }
  }
}

// Exige "Authorization: Bearer <token>". Com token válido, preenche req.usuario
// e segue; sem token, cai no errorHandler com 401.
export function autenticar(req: Request, _res: Response, next: NextFunction) {
  const cabecalho = req.headers.authorization;

  if (!cabecalho || !cabecalho.startsWith("Bearer ")) {
    return next(new ErroHttp(401, "Faça login para acessar."));
  }

  try {
    req.usuario = verificarToken(cabecalho.slice("Bearer ".length).trim());
    next();
  } catch (err) {
    // verificarToken já lança o 401 com a mensagem certa (expirada ou inválido).
    next(err);
  }
}
