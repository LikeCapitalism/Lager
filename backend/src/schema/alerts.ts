import { z } from "zod";

export const alertDto = z.object({
  itemId: z.string(),
  name: z.string(),
  sku: z.string(),
  quantity: z.int(),
  reorderPoint: z.int(),
});
