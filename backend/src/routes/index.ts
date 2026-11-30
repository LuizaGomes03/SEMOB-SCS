import { Router } from "express";

import authRoutes from "./auth.routes";
import operacaoRoutes from "./operacao.routes";
import anomaliaRoutes from "./anomalia.routes";
import feriadosRoutes from "./feriados.routes";
import { autenticar } from "../middlewares/autenticar";

const router = Router();

// Antes do autenticar: é aqui que se faz login, então não pode exigir login.
router.use("/auth", authRoutes);

// Daqui para baixo toda rota exige token. Um router.use só, em vez de colocar o
// autenticar rota por rota: quem criar uma rota nova não tem como esquecer de protegê-la.
router.use(autenticar);

router.use("/operacao", operacaoRoutes);
router.use("/anomalias", anomaliaRoutes);
router.use("/feriados", feriadosRoutes);

export default router;
