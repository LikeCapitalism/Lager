import { z } from "zod";
import { meDto } from "../schema/auth.js";
import { emptyDto, idParams } from "../schema/common.js";
import { workspaceBody, workspaceDto, workspacePatch } from "../schema/workspaces.js";
import { me, revokeSessions } from "../services/auth.js";
import { createWorkspace, deleteWorkspace, updateWorkspace, workspacesOf } from "../services/workspaces.js";
import type { App } from "./types.js";

export async function accountRoutes(app: App) {
  app.get("/me", { schema: { response: { 200: meDto } } }, (request) => me(request.userId));

  app.post("/me/sessions/revoke", { schema: { response: { 200: emptyDto } } }, async (request) => {
    await revokeSessions(request.userId);
    return {};
  });

  app.get("/workspaces", { schema: { response: { 200: z.array(workspaceDto) } } }, (request) =>
    workspacesOf(request.userId),
  );

  app.post("/workspaces", { schema: { body: workspaceBody, response: { 201: workspaceDto } } }, async (request, reply) => {
    reply.code(201);
    return createWorkspace(request.userId, request.body);
  });

  app.patch("/workspaces/:id", { schema: { params: idParams, body: workspacePatch, response: { 200: workspaceDto } } }, (request) =>
    updateWorkspace(request.userId, request.params.id, request.body),
  );

  app.delete("/workspaces/:id", { schema: { params: idParams } }, async (request, reply) => {
    await deleteWorkspace(request.userId, request.params.id);
    return reply.code(204).send();
  });
}
