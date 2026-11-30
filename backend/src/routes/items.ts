import { z } from "zod";
import { idParams } from "../schema/common.js";
import { categoriesDto, itemBody, itemDetailDto, itemDto, itemPatch, itemQuery } from "../schema/items.js";
import { requireRole } from "../middleware/auth.js";
import { createItem, deleteItem, exportCsv, getItem, listCategories, listItems, updateItem } from "../services/items.js";
import type { App } from "./types.js";

export async function itemRoutes(app: App) {
  app.get("/items", { schema: { querystring: itemQuery, response: { 200: z.array(itemDto) } } }, (request) =>
    listItems(request.workspaceId, request.query),
  );

  app.get("/items/categories", { schema: { response: { 200: categoriesDto } } }, (request) =>
    listCategories(request.workspaceId),
  );

  app.get("/items/export", async (request, reply) => {
    reply.header("content-type", "text/csv; charset=utf-8");
    reply.header("content-disposition", 'attachment; filename="lager-items.csv"');
    return exportCsv(request.workspaceId);
  });

  app.get("/items/:id", { schema: { params: idParams, response: { 200: itemDetailDto } } }, (request) =>
    getItem(request.workspaceId, request.params.id),
  );

  app.post("/items", { schema: { body: itemBody, response: { 201: itemDto } } }, async (request, reply) => {
    reply.code(201);
    return createItem(request.workspaceId, request.userId, request.body);
  });

  app.patch("/items/:id", { schema: { params: idParams, body: itemPatch, response: { 200: itemDto } } }, (request) =>
    updateItem(request.workspaceId, request.params.id, request.body),
  );

  app.delete("/items/:id", { schema: { params: idParams } }, async (request, reply) => {
    requireRole(request, "OWNER", "MANAGER", "DEVELOPER");
    await deleteItem(request.workspaceId, request.params.id);
    return reply.code(204).send();
  });
}
