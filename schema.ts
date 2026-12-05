import { pgTable, text, integer, timestamp, uniqueIndex } from "drizzle-orm/pg-core";
import { sql } from "drizzle-orm";

// One row per member. `userId` is the Netlify Identity user id (the account itself —
// email and password — lives in Netlify Identity, never in this table).
export const profiles = pgTable(
  "profiles",
  {
    userId: text("user_id").primaryKey(),
    pseudo: text().notNull(),
    age: integer().notNull(),
    city: text().notNull(),
    bio: text().notNull().default(""),
    interests: text().array().notNull().default(sql`'{}'::text[]`),
    photoVersion: text("photo_version"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex("profiles_pseudo_lower_idx").on(sql`lower(${t.pseudo})`)],
);

export type Profile = typeof profiles.$inferSelect;
