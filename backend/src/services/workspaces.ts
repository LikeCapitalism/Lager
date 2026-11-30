import type { z } from "zod";
import { db, type Role } from "../prisma/client.js";
import type { workspaceBody, workspaceDto, workspacePatch } from "../schema/workspaces.js";
import { forbidden, notFound } from "./errors.js";

type WorkspaceOut = z.output<typeof workspaceDto>;

export async function workspacesOf(userId: string): Promise<WorkspaceOut[]> {
  const memberships = await db.membership.findMany({
    where: { userId },
    include: { workspace: true },
    orderBy: { createdAt: "asc" },
  });
  return memberships.map(({ workspace, role }) => ({
    id: workspace.id,
    name: workspace.name,
    businessType: workspace.businessType,
    currency: workspace.currency,
    accent: workspace.accent,
    role,
  }));
}

export async function createWorkspace(userId: string, body: z.output<typeof workspaceBody>, role: Role = "OWNER"): Promise<WorkspaceOut> {
  const workspace = await db.workspace.create({
    data: { ...body, memberships: { create: { userId, role } } },
  });
  return { id: workspace.id, name: workspace.name, businessType: workspace.businessType, currency: workspace.currency, accent: workspace.accent, role };
}

async function membership(userId: string, workspaceId: string) {
  const found = await db.membership.findUnique({ where: { userId_workspaceId: { userId, workspaceId } } });
  if (!found) throw notFound("Workspace");
  return found;
}

export async function updateWorkspace(userId: string, workspaceId: string, body: z.output<typeof workspacePatch>): Promise<WorkspaceOut> {
  const { role } = await membership(userId, workspaceId);
  if (role === "STAFF") throw forbidden();
  const workspace = await db.workspace.update({ where: { id: workspaceId }, data: body });
  return { id: workspace.id, name: workspace.name, businessType: workspace.businessType, currency: workspace.currency, accent: workspace.accent, role };
}

export async function deleteWorkspace(userId: string, workspaceId: string) {
  const { role } = await membership(userId, workspaceId);
  if (role !== "OWNER") throw forbidden();
  await db.workspace.delete({ where: { id: workspaceId } });
}
