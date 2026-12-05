import type { Config } from "@netlify/functions";
import { getUser, verifyRequestOrigin } from "@netlify/identity";
import { eq } from "drizzle-orm";
import { db } from "../../db/index.js";
import { profiles } from "../../db/schema.js";
import { isPseudoTaken, isUniqueViolation, json, toPublic, validateProfile } from "../../lib/profile.js";

// GET  /api/profile  -> the signed-in member's profile (created from signup data on first visit)
// PUT  /api/profile  -> create or update the signed-in member's profile
export default async (req: Request) => {
  const user = await getUser();
  if (!user) return json({ error: "Veuillez vous connecter." }, 401);

  if (req.method === "GET") {
    let [row] = await db.select().from(profiles).where(eq(profiles.userId, user.id)).limit(1);

    if (!row) {
      // First visit after signup: create the profile from the data entered in the signup form.
      const meta = (user.userMetadata ?? {}) as Record<string, unknown>;
      const check = validateProfile({ pseudo: meta.pseudo, age: meta.age, city: meta.city, bio: "", interests: [] });
      if (check.ok && !(await isPseudoTaken(check.value.pseudo))) {
        try {
          [row] = await db
            .insert(profiles)
            .values({ userId: user.id, ...check.value })
            .onConflictDoNothing()
            .returning();
        } catch (e) {
          if (!isUniqueViolation(e)) throw e;
        }
        if (!row) [row] = await db.select().from(profiles).where(eq(profiles.userId, user.id)).limit(1);
      }
      if (!row) {
        // Signup data missing or pseudo already taken: the page asks the member to complete it.
        return json({
          profile: null,
          email: user.email,
          draft: { pseudo: meta.pseudo ?? "", age: meta.age ?? "", city: meta.city ?? "" },
        });
      }
    }
    return json({ profile: toPublic(row, user.email) });
  }

  if (req.method === "PUT") {
    try {
      verifyRequestOrigin(req);
    } catch {
      return json({ error: "Requête refusée." }, 403);
    }
    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return json({ error: "Données invalides." }, 400);
    }
    const check = validateProfile(body);
    if (!check.ok) return json({ error: check.error }, 422);
    if (await isPseudoTaken(check.value.pseudo, user.id)) {
      return json({ error: "Ce pseudo est déjà utilisé. Choisissez-en un autre." }, 409);
    }
    try {
      const [row] = await db
        .insert(profiles)
        .values({ userId: user.id, ...check.value })
        .onConflictDoUpdate({ target: profiles.userId, set: { ...check.value, updatedAt: new Date() } })
        .returning();
      return json({ profile: toPublic(row, user.email) });
    } catch (e) {
      if (isUniqueViolation(e)) return json({ error: "Ce pseudo est déjà utilisé. Choisissez-en un autre." }, 409);
      throw e;
    }
  }

  return json({ error: "Méthode non autorisée." }, 405);
};

export const config: Config = { path: "/api/profile" };
