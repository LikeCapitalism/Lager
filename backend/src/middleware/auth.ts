import type { FastifyReply, FastifyRequest } from "fastify";
import { db, type Role } from "../prisma/client.js";
import { forbidden, notFound, unauthorized } from "../services/errors.js";
import { readToken } from "../services/tokens.js";

declare module "fastify" {
  interface FastifyRequest {
    userId: string;
    workspaceId: string;
    role: Role;
  }
}

export async function authenticate(request: FastifyRequest, _reply: FastifyReply): Promise<void> {
  const header = request.headers.authorization;
  if (!header?.startsWith("Bearer ")) throw unauthorized();
  const claims = await readToken("access", header.slice(7));
  if (!claims) throw unauthorized();
  const user = await db.user.findUnique({ where: { id: claims.userId }, select: { tokenVersion: true } });
  if (!user || user.tokenVersion !== claims.version) throw unauthorized();
  request.userId = claims.userId;
}

export async function resolveWorkspace(request: FastifyRequest, _reply: FastifyReply): Promise<void> {
  const requested = request.headers["x-workspace-id"];
  const membership = await db.membership.findFirst({
    where: { userId: request.userId, ...(typeof requested === "string" ? { workspaceId: requested } : {}) },
    orderBy: { createdAt: "asc" },
  });
  if (!membership) throw notFound("Workspace");
  request.workspaceId = membership.workspaceId;
  request.role = membership.role;
}

export function requireRole(request: FastifyRequest, ...roles: Role[]): void {
  if (!roles.includes(request.role)) throw forbidden();
}
