import { jwtVerify, SignJWT } from "jose";
import { env } from "../env.js";

const secret = new TextEncoder().encode(env.JWT_SECRET);

type Kind = "access" | "refresh";

const lifetimes: Record<Kind, string> = { access: "15m", refresh: "30d" };

export interface TokenClaims {
  userId: string;
  version: number;
}

async function sign(kind: Kind, claims: TokenClaims): Promise<string> {
  return new SignJWT({ typ: kind, ver: claims.version })
    .setProtectedHeader({ alg: "HS256" })
    .setSubject(claims.userId)
    .setIssuedAt()
    .setExpirationTime(lifetimes[kind])
    .sign(secret);
}

export async function issuePair(claims: TokenClaims) {
  const [accessToken, refreshToken] = await Promise.all([sign("access", claims), sign("refresh", claims)]);
  return { accessToken, refreshToken };
}

export async function readToken(kind: Kind, token: string): Promise<TokenClaims | null> {
  try {
    const { payload } = await jwtVerify(token, secret, { algorithms: ["HS256"] });
    if (payload.typ !== kind || typeof payload.sub !== "string" || typeof payload.ver !== "number") return null;
    return { userId: payload.sub, version: payload.ver };
  } catch {
    return null;
  }
}
