import { Request, Response, NextFunction } from "express";
import * as authService from "../services/auth.service";
import { ErroHttp } from "../utils/datas";

export async function login(req: Request, res: Response, next: NextFunction) {
  try {
    // No Express 5, req.body fica undefined quando a requisição vem sem corpo JSON
    // (sem Content-Type: application/json, por exemplo). O "?? {}" evita o TypeError.
    const { email, senha } = req.body ?? {};

    // Confere o tipo além da presença: um { "email": ["a"] } passaria no "if (!email)"
    // e quebraria no .trim() do service com um 500.
    if (typeof email !== "string" || typeof senha !== "string" || !email.trim() || !senha) {
      throw new ErroHttp(400, "Informe e-mail e senha.");
    }

    res.json(await authService.login(email, senha));
  } catch (err) {
    next(err);
  }
}

// O middleware autenticar já leu o token e preencheu req.usuario. Serve para o app
// conferir, ao abrir, se o token guardado ainda vale e de quem é.
export function me(req: Request, res: Response) {
  res.json(req.usuario);
}
