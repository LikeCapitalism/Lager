import { z } from "zod";

export const locationDto = z.object({ id: z.string(), name: z.string() });
export const locationBody = z.object({ name: z.string().trim().min(1).max(120) });
