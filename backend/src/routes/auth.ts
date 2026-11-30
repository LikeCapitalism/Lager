import { loginBody, refreshBody, sessionDto, signupBody, tokenPairDto } from "../schema/auth.js";
import { login, refresh, signup } from "../services/auth.js";
import type { App } from "./types.js";

export async function authRoutes(app: App) {
  app.post("/auth/signup", { schema: { body: signupBody, response: { 201: sessionDto } } }, async (request, reply) => {
    reply.code(201);
    return signup(request.body);
  });

  app.post("/auth/login", { schema: { body: loginBody, response: { 200: sessionDto } } }, (request) => login(request.body));

  app.post("/auth/refresh", { schema: { body: refreshBody, response: { 200: tokenPairDto } } }, (request) =>
    refresh(request.body.refreshToken),
  );
}
