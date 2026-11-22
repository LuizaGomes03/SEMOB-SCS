import dns from "node:dns";
import net from "node:net";
import mongoose from "mongoose";

const defaultMongoDnsServers = ["1.1.1.1", "8.8.8.8"];

function configureMongoDns(): void {
  const configuredServers =
    process.env.MONGO_DNS_SERVERS?.split(",")
      .map((server) => server.trim())
      .filter(Boolean) ?? defaultMongoDnsServers;

  if (
    configuredServers.length === 0 ||
    configuredServers.some((server) => net.isIP(server) === 0)
  ) {
    throw new Error(
      "MONGO_DNS_SERVERS deve conter endereços IP separados por vírgula",
    );
  }

  dns.setServers(configuredServers);
  console.log(`[db] DNS configurado para MongoDB: ${configuredServers.join(", ")}`);
}

export async function connectDB(): Promise<void> {
  const uri = process.env.MONGO_URI;

  if (!uri) {
    throw new Error("MONGO_URI não definida no .env");
  }

  try {
    configureMongoDns();
    await mongoose.connect(uri);
    console.log("[db] Conectado ao MongoDB");
  } catch (err) {
    console.error("[db] Erro ao conectar no MongoDB:", (err as Error).message);
    process.exit(1);
  }
}