import { z } from "zod";
import { businessType, role } from "./common.js";
import { workspaceDto } from "./workspaces.js";

export const userDto = z.object({
  id: z.string(),
  email: z.email(),
  name: z.string(),
});

export const tokenPairDto = z.object({
  accessToken: z.string(),
  refreshToken: z.string(),
});

export const sessionDto = tokenPairDto.extend({
  user: userDto,
  workspaces: z.array(workspaceDto),
});

export const signupBody = z.object({
  name: z.string().trim().min(1).max(80),
  email: z.email().transform((value) => value.toLowerCase()),
  password: z.string().min(8).max(200),
  workspaceName: z.string().trim().min(1).max(80),
  businessType,
  role,
  currency: z.string().length(3).toUpperCase(),
  accent: z.string().min(1).max(20),
});

export const loginBody = z.object({
  email: z.email().transform((value) => value.toLowerCase()),
  password: z.string().min(1),
});

export const refreshBody = z.object({ refreshToken: z.string().min(1) });

export const meDto = z.object({
  user: userDto,
  workspaces: z.array(workspaceDto),
});
