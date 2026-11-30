import { z } from "zod";
import { alertDto } from "../schema/alerts.js";
import { idParams } from "../schema/common.js";
import { statsDto } from "../schema/dashboard.js";
import { locationBody, locationDto } from "../schema/locations.js";
import { db } from "../prisma/client.js";
import { dashboardStats, dismissAlert, listAlerts } from "../services/stats.js";
import type { App } from "./types.js";

export async function insightRoutes(app: App) {
  app.get("/dashboard/stats", { schema: { response: { 200: statsDto } } }, (request) => dashboardStats(request.workspaceId));

  app.get("/alerts", { schema: { response: { 200: z.array(alertDto) } } }, (request) => listAlerts(request.workspaceId));

  app.post("/alerts/:id/dismiss", { schema: { params: idParams } }, async (request, reply) => {
    await dismissAlert(request.workspaceId, request.params.id);
    return reply.code(204).send();
  });

  app.get("/locations", { schema: { response: { 200: z.array(locationDto) } } }, (request) =>
    db.location.findMany({ where: { workspaceId: request.workspaceId }, select: { id: true, name: true }, orderBy: { name: "asc" } }),
  );

  app.post("/locations", { schema: { body: locationBody, response: { 201: locationDto } } }, async (request, reply) => {
    reply.code(201);
    return db.location.upsert({
      where: { workspaceId_name: { workspaceId: request.workspaceId, name: request.body.name } },
      create: { workspaceId: request.workspaceId, name: request.body.name },
      update: {},
      select: { id: true, name: true },
    });
  });
}
