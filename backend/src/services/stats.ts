import type { z } from "zod";
import { db } from "../prisma/client.js";
import type { alertDto } from "../schema/alerts.js";
import type { statsDto } from "../schema/dashboard.js";
import { cached, invalidate, statsKey } from "./cache.js";
import { notFound } from "./errors.js";

export function dashboardStats(workspaceId: string): Promise<z.output<typeof statsDto>> {
  return cached(statsKey(workspaceId), 30, async () => {
    const startOfDay = new Date();
    startOfDay.setUTCHours(0, 0, 0, 0);
    const [workspace, totalSkus, lowStock, outOfStock, todayMovements, value] = await Promise.all([
      db.workspace.findUniqueOrThrow({ where: { id: workspaceId }, select: { currency: true } }),
      db.item.count({ where: { workspaceId } }),
      db.item.count({ where: { workspaceId, quantity: { gt: 0, lte: db.item.fields.reorderPoint } } }),
      db.item.count({ where: { workspaceId, quantity: { lte: 0 } } }),
      db.movement.count({ where: { workspaceId, createdAt: { gte: startOfDay } } }),
      db.$queryRaw<{ total: bigint | null }[]>`SELECT SUM(quantity * "unitCostCents")::bigint AS total FROM "Item" WHERE "workspaceId" = ${workspaceId}`,
    ]);
    return {
      totalSkus,
      lowStock,
      outOfStock,
      todayMovements,
      warehouseValueCents: Number(value[0]?.total ?? 0n),
      currency: workspace.currency,
    };
  });
}

export async function listAlerts(workspaceId: string): Promise<z.output<typeof alertDto>[]> {
  const rows = await db.item.findMany({
    where: { workspaceId, alertDismissed: false, quantity: { lte: db.item.fields.reorderPoint } },
    orderBy: [{ quantity: "asc" }, { name: "asc" }],
    select: { id: true, name: true, sku: true, quantity: true, reorderPoint: true },
  });
  return rows.map(({ id, ...rest }) => ({ itemId: id, ...rest }));
}

export async function dismissAlert(workspaceId: string, itemId: string) {
  const { count } = await db.item.updateMany({ where: { id: itemId, workspaceId }, data: { alertDismissed: true } });
  if (count === 0) throw notFound("Item");
  await invalidate(statsKey(workspaceId));
}
