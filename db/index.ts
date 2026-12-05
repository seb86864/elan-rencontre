import { drizzle } from "drizzle-orm/neon-http";
import * as schema from "./schema.js";

const databaseUrl =
  process.env.NETLIFY_DATABASE_URL || process.env.DATABASE_URL;

if (!databaseUrl) {
  throw new Error("Missing database connection URL");
}

export const db = drizzle(databaseUrl, { schema });
