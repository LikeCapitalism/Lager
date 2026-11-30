import type { z } from "zod";
import { db } from "../prisma/client.js";
import type { loginBody, signupBody } from "../schema/auth.js";
import { conflict, HttpError, unauthorized } from "./errors.js";
import { hashPassword, verifyPassword } from "./passwords.js";
import { issuePair, readToken } from "./tokens.js";
import { createWorkspace, workspacesOf } from "./workspaces.js";

async function session(user: { id: string; email: string; name: string; tokenVersion: number }) {
  const [tokens, workspaces] = await Promise.all([
    issuePair({ userId: user.id, version: user.tokenVersion }),
    workspacesOf(user.id),
  ]);
  return { ...tokens, user: { id: user.id, email: user.email, name: user.name }, workspaces };
}

export async function signup(body: z.output<typeof signupBody>) {
  const existing = await db.user.findUnique({ where: { email: body.email } });
  if (existing) throw conflict("An account with this email already exists");
  const user = await db.user.create({
    data: { email: body.email, name: body.name, passwordHash: await hashPassword(body.password) },
  });
  await createWorkspace(
    user.id,
    { name: body.workspaceName, businessType: body.businessType, currency: body.currency, accent: body.accent },
    body.role,
  );
  return session(user);
}

export async function login(body: z.output<typeof loginBody>) {
  const user = await db.user.findUnique({ where: { email: body.email } });
  if (!user || !(await verifyPassword(body.password, user.passwordHash))) {
    throw new HttpError(401, "Email or password is incorrect");
  }
  return session(user);
}

export async function refresh(refreshToken: string) {
  const claims = await readToken("refresh", refreshToken);
  if (!claims) throw unauthorized();
  const user = await db.user.findUnique({ where: { id: claims.userId } });
  if (!user || user.tokenVersion !== claims.version) throw unauthorized();
  return issuePair({ userId: user.id, version: user.tokenVersion });
}

export async function me(userId: string) {
  const user = await db.user.findUniqueOrThrow({ where: { id: userId }, select: { id: true, email: true, name: true } });
  return { user, workspaces: await workspacesOf(userId) };
}

export async function revokeSessions(userId: string) {
  await db.user.update({ where: { id: userId }, data: { tokenVersion: { increment: 1 } } });
}
