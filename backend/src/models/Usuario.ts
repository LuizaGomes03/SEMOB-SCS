import mongoose, { Schema, Document } from "mongoose";

// Os dois perfis têm o mesmo acesso hoje. O perfil só é guardado e devolvido no login,
// para o app poder mostrar quem está usando e, no futuro, separar permissões.
export const perfis = ["gestor", "fiscal"] as const;
export type Perfil = (typeof perfis)[number];

export interface IUsuario extends Document {
  nome: string;
  email: string;
  senhaHash: string;
  perfil: Perfil;
}

const usuarioSchema = new Schema<IUsuario>(
  {
    nome: { type: String, required: true, trim: true },
    // lowercase e trim fazem o Mongoose normalizar o e-mail ao salvar. Assim
    // "Luiza.Gomes@..." e "luiza.gomes@..." são o mesmo usuário, e o unique
    // (que vira um índice único no MongoDB) impede cadastro duplicado.
    email: { type: String, required: true, unique: true, lowercase: true, trim: true },
    // select: false tira o campo de toda consulta que não peça por ele com
    // .select("+senhaHash"). Assim o hash não vaza por descuido numa listagem
    // ou num res.json(usuario).
    senhaHash: { type: String, required: true, select: false },
    perfil: { type: String, required: true, enum: perfis },
  },
  // timestamps cria createdAt e updatedAt sozinho: ajuda a saber quando a senha
  // de alguém foi trocada pelo seed.
  { collection: "usuarios", timestamps: true }
);

export default mongoose.model<IUsuario>("Usuario", usuarioSchema);
