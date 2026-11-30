import { Redis } from "ioredis";
import { env } from "../env.js";

const redis = env.REDIS_URL
  ? new Redis(env.REDIS_URL, { lazyConnect: true, maxRetriesPerRequest: 1, enableOfflineQueue: false })
  : null;

redis?.on("error", () => undefined);

async function attempt<T>(operation: (client: Redis) => Promise<T>): Promise<T | null> {
  if (!redis) return null;
  try {
    if (redis.status === "wait") await redis.connect();
    return await operation(redis);
  } catch {
    return null;
  }
}

export async function cached<T>(key: string, ttlSeconds: number, load: () => Promise<T>): Promise<T> {
  const hit = await attempt((client) => client.get(key));
  if (hit) return JSON.parse(hit) as T;
  const value = await load();
  await attempt((client) => client.set(key, JSON.stringify(value), "EX", ttlSeconds));
  return value;
}

export async function invalidate(...keys: string[]): Promise<void> {
  if (keys.length > 0) await attempt((client) => client.del(...keys));
}

export const statsKey = (workspaceId: string) => `lager:stats:${workspaceId}`;

export async function closeCache(): Promise<void> {
  await attempt((client) => client.quit());
}
