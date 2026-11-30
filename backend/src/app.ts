import cors from "@fastify/cors";
import Fastify, { type FastifyError } from "fastify";
import { hasZodFastifySchemaValidationErrors, serializerCompiler, validatorCompiler, type ZodTypeProvider } from "fastify-type-provider-zod";
import { authenticate, resolveWorkspace } from "./middleware/auth.js";
import { Prisma } from "./prisma/client.js";
import { accountRoutes } from "./routes/account.js";
import { authRoutes } from "./routes/auth.js";
import { insightRoutes } from "./routes/insights.js";
import { itemRoutes } from "./routes/items.js";
import { movementRoutes } from "./routes/movements.js";
import type { App } from "./routes/types.js";
import { HttpError } from "./services/errors.js";

export async function buildApp() {
  const app = Fastify({ logger: true }).withTypeProvider<ZodTypeProvider>();
  app.setValidatorCompiler(validatorCompiler);
  app.setSerializerCompiler(serializerCompiler);

  app.setErrorHandler((error: FastifyError, request, reply) => {
    if (hasZodFastifySchemaValidationErrors(error)) {
      const first = error.validation[0];
      return reply.code(400).send({ error: first ? `${first.instancePath.slice(1) || "body"}: ${first.message}` : "Invalid request" });
    }
    if (error instanceof HttpError) return reply.code(error.statusCode).send({ error: error.message });
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === "P2002") {
      return reply.code(409).send({ error: "That value is already in use" });
    }
    request.log.error(error);
    return reply.code(error.statusCode ?? 500).send({ error: error.statusCode ? error.message : "Something went wrong" });
  });

  await app.register(cors, {
    origin: true,
    allowedHeaders: ["authorization", "content-type", "x-workspace-id"],
    methods: ["GET", "POST", "PATCH", "DELETE"],
  });

  app.get("/health", () => ({ ok: true }));

  await app.register(
    async (api: App) => {
      await api.register(authRoutes);
      await api.register(async (authed: App) => {
        authed.addHook("preHandler", authenticate);
        await authed.register(accountRoutes);
        await authed.register(async (scoped: App) => {
          scoped.addHook("preHandler", resolveWorkspace);
          await scoped.register(itemRoutes);
          await scoped.register(movementRoutes);
          await scoped.register(insightRoutes);
        });
      });
    },
    { prefix: "/api/v1" },
  );

  return app;
}
