import type { z } from "zod";
import { db, type Prisma } from "../prisma/client.js";
import type { itemBody, itemDto, itemPatch, itemQuery } from "../schema/items.js";
import { invalidate, statsKey } from "./cache.js";
import { conflict, notFound } from "./errors.js";

const include = {
  supplier: { select: { name: true } },
  location: { select: { name: true } },
  variants: { orderBy: { name: "asc" } },
} satisfies Prisma.ItemInclude;

type ItemRow = Prisma.ItemGetPayload<{ include: typeof include }>;

export function stockStatus(quantity: number, reorderPoint: number) {
  if (quantity <= 0) return "out" as const;
  if (quantity <= reorderPoint) return "low" as const;
  return "ok" as const;
}

export function toItemDto(row: ItemRow): z.output<typeof itemDto> {
  return {
    id: row.id,
    name: row.name,
    sku: row.sku,
    barcode: row.barcode,
    category: row.category,
    imageUrl: row.imageUrl,
    quantity: row.quantity,
    reorderPoint: row.reorderPoint,
    unitCostCents: row.unitCostCents,
    supplier: row.supplier?.name ?? null,
    location: row.location?.name ?? null,
    status: stockStatus(row.quantity, row.reorderPoint),
    variants: row.variants.map(({ id, name, sku, quantity }) => ({ id, name, sku, quantity })),
    updatedAt: row.updatedAt.toISOString(),
  };
}

function connectNamed(workspaceId: string, name: string | null | undefined) {
  if (name === undefined) return undefined;
  if (name === null || name === "") return { disconnect: true };
  return {
    connectOrCreate: {
      where: { workspaceId_name: { workspaceId, name } },
      create: { workspaceId, name },
    },
  };
}

export async function listItems(workspaceId: string, query: z.output<typeof itemQuery>) {
  const where: Prisma.ItemWhereInput = { workspaceId };
  if (query.q) {
    where.OR = [
      { name: { contains: query.q, mode: "insensitive" } },
      { sku: { contains: query.q, mode: "insensitive" } },
      { barcode: query.q },
    ];
  }
  if (query.category) where.category = query.category;
  if (query.barcode) where.barcode = query.barcode;
  if (query.filter === "out") where.quantity = { lte: 0 };
  if (query.filter === "low") where.quantity = { gt: 0, lte: db.item.fields.reorderPoint };
  const rows = await db.item.findMany({ where, include, orderBy: { name: "asc" } });
  return rows.map(toItemDto);
}

export async function listCategories(workspaceId: string) {
  const rows = await db.item.findMany({
    where: { workspaceId, category: { not: null } },
    distinct: ["category"],
    select: { category: true },
    orderBy: { category: "asc" },
  });
  return rows.flatMap((row) => (row.category ? [row.category] : []));
}

export async function getItem(workspaceId: string, id: string) {
  const row = await db.item.findFirst({ where: { id, workspaceId }, include });
  if (!row) throw notFound("Item");
  const history = await db.movement.findMany({
    where: { itemId: id },
    orderBy: { createdAt: "desc" },
    take: 30,
    select: { createdAt: true, resultingQty: true },
  });
  return {
    ...toItemDto(row),
    history: history.reverse().map((point) => ({ at: point.createdAt.toISOString(), quantity: point.resultingQty })),
  };
}

async function ensureSkuFree(workspaceId: string, sku: string, exceptId?: string) {
  const taken = await db.item.findFirst({ where: { workspaceId, sku, NOT: exceptId ? { id: exceptId } : undefined } });
  if (taken) throw conflict(`SKU ${sku} is already in use`);
}

export async function createItem(workspaceId: string, userId: string, body: z.output<typeof itemBody>) {
  await ensureSkuFree(workspaceId, body.sku);
  const row = await db.$transaction(async (tx) => {
    const item = await tx.item.create({
      data: {
        workspace: { connect: { id: workspaceId } },
        name: body.name,
        sku: body.sku,
        barcode: body.barcode ?? null,
        category: body.category ?? null,
        imageUrl: body.imageUrl ?? null,
        quantity: body.quantity,
        reorderPoint: body.reorderPoint,
        unitCostCents: body.unitCostCents,
        supplier: connectNamed(workspaceId, body.supplier),
        location: connectNamed(workspaceId, body.location),
        variants: body.variants ? { create: body.variants } : undefined,
      },
      include,
    });
    if (body.quantity > 0) {
      await tx.movement.create({
        data: { workspaceId, itemId: item.id, userId, type: "RESTOCK", delta: body.quantity, resultingQty: body.quantity, reason: "Initial stock" },
      });
    }
    return item;
  });
  await invalidate(statsKey(workspaceId));
  return toItemDto(row);
}

export async function updateItem(workspaceId: string, id: string, body: z.output<typeof itemPatch>) {
  const existing = await db.item.findFirst({ where: { id, workspaceId }, select: { id: true } });
  if (!existing) throw notFound("Item");
  if (body.sku) await ensureSkuFree(workspaceId, body.sku, id);
  const row = await db.$transaction(async (tx) => {
    if (body.variants) await tx.itemVariant.deleteMany({ where: { itemId: id } });
    return tx.item.update({
      where: { id },
      data: {
        name: body.name,
        sku: body.sku,
        barcode: body.barcode,
        category: body.category,
        imageUrl: body.imageUrl,
        reorderPoint: body.reorderPoint,
        unitCostCents: body.unitCostCents,
        supplier: connectNamed(workspaceId, body.supplier),
        location: connectNamed(workspaceId, body.location),
        variants: body.variants ? { create: body.variants } : undefined,
      },
      include,
    });
  });
  await invalidate(statsKey(workspaceId));
  return toItemDto(row);
}

export async function deleteItem(workspaceId: string, id: string) {
  const { count } = await db.item.deleteMany({ where: { id, workspaceId } });
  if (count === 0) throw notFound("Item");
  await invalidate(statsKey(workspaceId));
}

export async function exportCsv(workspaceId: string) {
  const rows = await db.item.findMany({ where: { workspaceId }, include, orderBy: { name: "asc" } });
  const escape = (value: string | number | null) => {
    const text = value === null ? "" : String(value);
    return /[",\n]/.test(text) ? `"${text.replaceAll('"', '""')}"` : text;
  };
  const header = ["sku", "name", "category", "barcode", "quantity", "reorder_point", "unit_cost_cents", "supplier", "location"];
  const lines = rows.map((row) =>
    [row.sku, row.name, row.category, row.barcode, row.quantity, row.reorderPoint, row.unitCostCents, row.supplier?.name ?? null, row.location?.name ?? null]
      .map(escape)
      .join(","),
  );
  return [header.join(","), ...lines].join("\n");
}
