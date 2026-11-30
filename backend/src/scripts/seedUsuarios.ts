import "dotenv/config";
import mongoose from "mongoose";
import bcrypt from "bcryptjs";
import { connectDB } from "../config/db";
import Usuario, { Perfil } from "../models/Usuario";

// Não existe cadastro pela API: os usuários nascem aqui. Rodar de novo não duplica
// (o upsert procura pelo e-mail), só atualiza nome, perfil e senha.
// Uso: npm run seed:usuarios
const usuarios: { nome: string; email: string; perfil: Perfil }[] = [
  { nome: "Luiza Gomes", email: "luiza.gomes@semob.saocaetanodosul.sp.gov.br", perfil: "gestor" },
  { nome: "Fiscal de Transporte", email: "fiscal.transporte@semob.saocaetanodosul.sp.gov.br", perfil: "fiscal" },
];

async function main() {
  // A senha vem do .env para não ficar escrita no código (e no histórico do git).
  const senha = process.env.SEED_SENHA;
  if (!senha) {
    throw new Error("SEED_SENHA não definida no .env");
  }

  await connectDB();

  // Custo 10 = 2^10 rodadas de hash. É o padrão do bcrypt: rápido o bastante para o
  // login (~100 ms) e lento o bastante para tornar caro testar milhões de senhas.
  const senhaHash = await bcrypt.hash(senha, 10);

  for (const u of usuarios) {
    // runValidators faz o enum do perfil valer também no update (por padrão não vale).
    await Usuario.updateOne(
      { email: u.email },
      { $set: { ...u, senhaHash } },
      { upsert: true, runValidators: true }
    );
    console.log(`[seed] ${u.email} (${u.perfil})`);
  }
}

main()
  .catch((err) => {
    console.error("[seed] Erro:", (err as Error).message);
    process.exitCode = 1;
  })
  // Sem desconectar, a conexão aberta mantém o processo vivo e o script nunca termina.
  .finally(() => mongoose.disconnect());
