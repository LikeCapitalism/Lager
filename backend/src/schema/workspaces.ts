import { z } from "zod";
import { businessType, role } from "./common.js";

export const workspaceDto = z.object({
  id: z.string(),
  name: z.string(),
  businessType,
  currency: z.string(),
  accent: z.string(),
  role,
});

const workspaceFields = z.object({
  name: z.string().trim().min(1).max(80),
  businessType,
  currency: z.string().length(3).toUpperCase(),
  accent: z.string().min(1).max(20),
});

export const workspaceBody = workspaceFields.extend({ accent: workspaceFields.shape.accent.default("Indigo") });

export const workspacePatch = workspaceFields.partial();
