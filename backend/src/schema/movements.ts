import { z } from "zod";
import { movementType } from "./common.js";

export const movementDto = z.object({
  id: z.string(),
  itemId: z.string(),
  itemName: z.string(),
  type: movementType,
  delta: z.int(),
  resultingQty: z.int(),
  reason: z.string().nullable(),
  toLocation: z.string().nullable(),
  userName: z.string().nullable(),
  createdAt: z.iso.datetime(),
});

export const movementBody = z
  .object({
    itemId: z.string().min(1),
    type: movementType,
    quantity: z.int().min(0),
    reason: z.string().trim().max(500).optional(),
    toLocation: z.string().trim().min(1).max(200).optional(),
  })
  .refine((body) => body.type === "COUNT" || body.quantity > 0, {
    message: "Quantity must be greater than zero",
    path: ["quantity"],
  })
  .refine((body) => body.type !== "TRANSFER" || body.toLocation !== undefined, {
    message: "Transfers need a destination",
    path: ["toLocation"],
  });

export const movementQuery = z.object({
  itemId: z.string().optional(),
  limit: z.coerce.number().int().min(1).max(200).default(50),
});
