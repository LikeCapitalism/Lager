import "dotenv/config";
import { z } from "zod";

const schema = z.object({
  DATABASE_URL: z.string().min(1),
  REDIS_URL: z.string().optional(),
  JWT_SECRET: z.string().min(16),
  PORT: z.coerce.number().int().default(8080),
  HOST: z.string().default("0.0.0.0"),
});

export const env = schema.parse(process.env);
