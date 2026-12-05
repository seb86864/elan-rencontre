import type { Config, Context } from "@netlify/functions";
import { getUser, verifyRequestOrigin } from "@netlify/identity";
import { getStore } from "@netlify/blobs";
import { eq } from "drizzle-orm";
import { db } from "../../db/index.js";
import { profiles } from "../../db/schema.js";
import { json, toPublic } from "../../lib/profile.js";

const MAX_BYTES = 3 * 1024 * 1024;
const photos = () => getStore({ name: "profile-photos", consistency: "strong" });

// Checks the file signature so only real JPEG / PNG / WebP images are stored.
function sniff(b: Uint8Array): string | null {
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return "image/jpeg";
  if (b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) return "image/png";
  if (b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 && b[8] === 0x57 && b[9] === 0x45 && b[10] === 0x42 && b[11] === 0x50) return "image/webp";
  return null;
}

// PUT    /api/profile/photo   -> upload / replace the signed-in member's photo
// DELETE /api/profile/photo   -> remove it
// GET    /api/photos/:userId  -> serve a member photo (members only)
export default async (req: Request, context: Context) => {
  const user = await getUser();
  if (!user) return json({ error: "Veuillez vous connecter." }, 401);

  if (req.method === "GET" && context.params.userId) {
    const result = await photos().getWithMetadata(context.params.userId, { type: "arrayBuffer" });
    if (!result) return new Response("Not found", { status: 404 });
    return new Response(result.data, {
      headers: {
        "Content-Type": String(result.metadata.contentType ?? "image/jpeg"),
        "Cache-Control": "private, max-age=86400",
        "X-Content-Type-Options": "nosniff",
      },
    });
  }

  if (context.params.userId) return json({ error: "Méthode non autorisée." }, 405);

  try {
    verifyRequestOrigin(req);
  } catch {
    return json({ error: "Requête refusée." }, 403);
  }

  const [row] = await db.select().from(profiles).where(eq(profiles.userId, user.id)).limit(1);
  if (!row) return json({ error: "Enregistrez d’abord votre profil." }, 409);

  if (req.method === "PUT") {
    const declared = Number(req.headers.get("content-length") ?? 0);
    if (declared > MAX_BYTES) return json({ error: "Photo trop lourde (3 Mo maximum)." }, 413);
    const bytes = new Uint8Array(await req.arrayBuffer());
    if (bytes.byteLength === 0) return json({ error: "Aucune photo reçue." }, 400);
    if (bytes.byteLength > MAX_BYTES) return json({ error: "Photo trop lourde (3 Mo maximum)." }, 413);
    const contentType = sniff(bytes);
    if (!contentType) return json({ error: "Format non pris en charge (JPEG, PNG ou WebP)." }, 415);

    await photos().set(user.id, bytes.buffer as ArrayBuffer, { metadata: { contentType } });
    const [updated] = await db
      .update(profiles)
      .set({ photoVersion: Date.now().toString(36), updatedAt: new Date() })
      .where(eq(profiles.userId, user.id))
      .returning();
    return json({ profile: toPublic(updated, user.email) });
  }

  if (req.method === "DELETE") {
    await photos().delete(user.id);
    const [updated] = await db
      .update(profiles)
      .set({ photoVersion: null, updatedAt: new Date() })
      .where(eq(profiles.userId, user.id))
      .returning();
    return json({ profile: toPublic(updated, user.email) });
  }

  return json({ error: "Méthode non autorisée." }, 405);
};

export const config: Config = { path: ["/api/profile/photo", "/api/photos/:userId"] };
