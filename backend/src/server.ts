import { buildApp } from "./app.js";
import { env } from "./env.js";
import { db } from "./prisma/client.js";
import { closeCache } from "./services/cache.js";

const app = await buildApp();

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.once(signal, async () => {
    await app.close();
    await Promise.all([db.$disconnect(), closeCache()]);
    process.exit(0);
  });
}

await app.listen({ port: env.PORT, host: env.HOST });
