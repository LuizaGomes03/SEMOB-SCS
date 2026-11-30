import { Router } from "express";
import * as authController from "../controllers/auth.controller";
import { autenticar } from "../middlewares/autenticar";

const router = Router();

// POST /api/auth/login { email, senha } → { token, usuario: { id, nome, email, perfil } }
router.post("/login", authController.login);

// GET /api/auth/me (Authorization: Bearer <token>) → { id, nome, email, perfil }
// O login fica aberto (é onde se pega o token), o /me não: por isso o autenticar é por rota aqui.
router.get("/me", autenticar, authController.me);

export default router;
