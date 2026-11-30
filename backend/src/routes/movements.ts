import { z } from "zod";
import { movementBody, movementDto, movementQuery } from "../schema/movements.js";
import { listMovements, recordMovement } from "../services/movements.js";
import type { App } from "./types.js";

export async function movementRoutes(app: App) {
  app.get("/movements", { schema: { querystring: movementQuery, response: { 200: z.array(movementDto) } } }, (request) =>
    listMovements(request.workspaceId, request.query.itemId, request.query.limit),
  );

  app.post("/movements", { schema: { body: movementBody, response: { 201: movementDto } } }, async (request, reply) => {
    reply.code(201);
    return recordMovement(request.workspaceId, request.userId, request.body);
  });
}
