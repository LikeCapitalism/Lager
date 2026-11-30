import type { z } from "zod";
import { db, type Prisma } from "../prisma/client.js";
import type { movementBody, movementDto } from "../schema/movements.js";
import { invalidate, statsKey } from "./cache.js";
import { conflict, notFound } from "./errors.js";

const include = {
  item: { select: { name: true } },
  user: { select: { name: true } },
  toLocation: { select: { name: true } },
} satisfies Prisma.MovementInclude;

type MovementRow = Prisma.MovementGetPayload<{ include: typeof include }>;

function toMovementDto(row: MovementRow): z.output<typeof movementDto> {
  return {
    id: row.id,
    itemId: row.itemId,
    itemName: row.item.name,
    type: row.type,
    delta: row.delta,
    resultingQty: row.resultingQty,
    reason: row.reason,
    toLocation: row.toLocation?.name ?? null,
    userName: row.user?.name ?? null,
    createdAt: row.createdAt.toISOString(),
  };
}

export async function listMovements(workspaceId: string, itemId: string | undefined, limit: number) {
  const rows = await db.movement.findMany({
    where: { workspaceId, ...(itemId ? { itemId } : {}) },
    include,
    orderBy: { createdAt: "desc" },
    take: limit,
  });
  return rows.map(toMovementDto);
}

export async function recordMovement(workspaceId: string, userId: string, body: z.output<typeof movementBody>) {
  const row = await db.$transaction(async (tx) => {
    const item = await tx.item.findFirst({ where: { id: body.itemId, workspaceId }, select: { id: true } });
    if (!item) throw notFound("Item");

    let delta: number;
    if (body.type === "COUNT") {
      const [locked] = await tx.$queryRaw<{ quantity: number }[]>`SELECT quantity FROM "Item" WHERE id = ${item.id} FOR UPDATE`;
      delta = body.quantity - (locked?.quantity ?? 0);
      await tx.item.update({ where: { id: item.id }, data: { quantity: body.quantity, alertDismissed: false } });
    } else if (body.type === "RESTOCK") {
      delta = body.quantity;
      await tx.item.update({ where: { id: item.id }, data: { quantity: { increment: delta }, alertDismissed: false } });
    } else {
      delta = -body.quantity;
      const { count } = await tx.item.updateMany({
        where: { id: item.id, quantity: { gte: body.quantity } },
        data: { quantity: { decrement: body.quantity }, alertDismissed: false },
      });
      if (count === 0) throw conflict("Not enough stock for this movement");
    }

    const updated = await tx.item.findUniqueOrThrow({ where: { id: item.id }, select: { quantity: true } });
    const toLocation = body.toLocation
      ? await tx.location.upsert({
          where: { workspaceId_name: { workspaceId, name: body.toLocation } },
          create: { workspaceId, name: body.toLocation },
          update: {},
        })
      : null;

    return tx.movement.create({
      data: {
        workspaceId,
        itemId: item.id,
        userId,
        type: body.type,
        delta,
        resultingQty: updated.quantity,
        reason: body.reason ?? null,
        toLocationId: toLocation?.id ?? null,
      },
      include,
    });
  });
  await invalidate(statsKey(workspaceId));
  return toMovementDto(row);
}
