import { sql } from "drizzle-orm";
import { db } from "../db/index.js";
import { profiles, type Profile } from "../db/schema.js";

export const PSEUDO_RE = /^[a-zA-Z0-9._-]{3,20}$/;

export const json = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json" },
  });

export async function isPseudoTaken(pseudo: string): Promise<boolean> {
  const result = await db
    .select()
    .from(profiles)
    .where(sql`lower(${profiles.pseudo}) = lower(${pseudo})`)
    .limit(1);

  return result.length > 0;
}
