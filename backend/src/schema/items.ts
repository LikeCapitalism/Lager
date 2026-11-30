import { z } from "zod";
import { stockStatus } from "./common.js";

const variantDto = z.object({
  id: z.string(),
  name: z.string(),
  sku: z.string(),
  quantity: z.int(),
});

export const itemDto = z.object({
  id: z.string(),
  name: z.string(),
  sku: z.string(),
  barcode: z.string().nullable(),
  category: z.string().nullable(),
  imageUrl: z.string().nullable(),
  quantity: z.int(),
  reorderPoint: z.int(),
  unitCostCents: z.int(),
  supplier: z.string().nullable(),
  location: z.string().nullable(),
  status: stockStatus,
  variants: z.array(variantDto),
  updatedAt: z.iso.datetime(),
});

export const itemDetailDto = itemDto.extend({
  history: z.array(z.object({ at: z.iso.datetime(), quantity: z.int() })),
});

const optionalText = z.string().trim().max(200).nullable().optional();

const itemFields = z.object({
  name: z.string().trim().min(1).max(200),
  sku: z.string().trim().min(1).max(64),
  barcode: optionalText,
  category: optionalText,
  imageUrl: z.url().nullable().optional(),
  reorderPoint: z.int().min(0),
  unitCostCents: z.int().min(0),
  supplier: optionalText,
  location: optionalText,
  variants: z
    .array(z.object({ name: z.string().trim().min(1), sku: z.string().trim().min(1), quantity: z.int().min(0) }))
    .optional(),
});

export const itemBody = itemFields.extend({
  quantity: z.int().min(0).default(0),
  reorderPoint: z.int().min(0).default(0),
  unitCostCents: z.int().min(0).default(0),
});

export const itemPatch = itemFields.partial();

export const itemQuery = z.object({
  q: z.string().trim().optional(),
  filter: z.enum(["all", "low", "out"]).default("all"),
  category: z.string().optional(),
  barcode: z.string().optional(),
});

export const categoriesDto = z.array(z.string());
