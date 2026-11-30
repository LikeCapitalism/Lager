import { z } from "zod";

export const statsDto = z.object({
  totalSkus: z.int(),
  lowStock: z.int(),
  outOfStock: z.int(),
  todayMovements: z.int(),
  warehouseValueCents: z.int(),
  currency: z.string(),
});
