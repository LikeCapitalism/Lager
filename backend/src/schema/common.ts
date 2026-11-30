import { z } from "zod";

export const businessType = z.enum(["RETAIL", "RESTAURANT", "WAREHOUSE", "WORKSHOP", "ECOMMERCE", "EXPLORING"]);
export const role = z.enum(["OWNER", "MANAGER", "STAFF", "DEVELOPER"]);
export const movementType = z.enum(["RESTOCK", "SALE", "DAMAGE", "TRANSFER", "COUNT"]);
export const stockStatus = z.enum(["ok", "low", "out"]);

export const idParams = z.object({ id: z.string().min(1) });
export const errorDto = z.object({ error: z.string() });
export const emptyDto = z.object({});
