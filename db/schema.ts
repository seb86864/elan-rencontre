import { pgTable, text, integer, timestamp, uniqueIndex } from "drizzle-orm/pg-core";
import { sql } from "drizzle-orm";

export const profiles = pgTable(
  "profiles",
  {
    userId: text("user_id").primaryKey(),
    pseudo: text("pseudo").notNull(),
    age: integer("age").notNull(),
    city: text("city").notNull(),
    bio: text("bio").default("").notNull(),
    interests: text("interests").array().default(sql`'{}'::text[]`).notNull(),
    photoVersion: text("photo_version"),
    createdAt: timestamp("created_at", { withTimezone: true }).defaultNow().notNull(),
    updatedAt: timestamp("updated_at", { withTimezone: true }).defaultNow().notNull(),
  },
  (table) => [
    uniqueIndex("profiles_pseudo_lower_idx").on(sql`lower(${table.pseudo})`),
  ]
);
