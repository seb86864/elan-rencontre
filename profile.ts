import { sql } from "drizzle-orm";
import { db } from "../db/index.js";
import { profiles, type Profile } from "../db/schema.js";

export const PSEUDO_RE = /^[\p{L}\p{N}_.-]{3,20}$/u;
export const MIN_AGE = 18;
export const MAX_AGE = 99;
export const MAX_BIO = 600;
export const MAX_INTERESTS = 12;

export type ProfileInput = {
  pseudo: string;
  age: number;
  city: string;
  bio: string;
  interests: string[];
};

const clean = (v: unknown) => (typeof v === "string" ? v.replace(/\s+/g, " ").trim() : "");

/** Validates untrusted input. Returns the cleaned values or a French error message. */
export function validateProfile(raw: Record<string, unknown>): { ok: true; value: ProfileInput } | { ok: false; error: string } {
  const pseudo = clean(raw.pseudo);
  if (!PSEUDO_RE.test(pseudo)) {
    return { ok: false, error: "Le pseudo doit contenir 3 à 20 caractères (lettres, chiffres, point, tiret ou souligné)." };
  }
  const age = Number(raw.age);
  if (!Number.isInteger(age) || age < MIN_AGE || age > MAX_AGE) {
    return { ok: false, error: `Élan est réservé aux personnes majeures (${MIN_AGE} à ${MAX_AGE} ans).` };
  }
  const city = clean(raw.city);
  if (city.length < 2 || city.length > 60) {
    return { ok: false, error: "Indiquez une ville (2 à 60 caractères)." };
  }
  const bio = typeof raw.bio === "string" ? raw.bio.trim() : "";
  if (bio.length > MAX_BIO) {
    return { ok: false, error: `La description ne doit pas dépasser ${MAX_BIO} caractères.` };
  }
  const list = Array.isArray(raw.interests) ? raw.interests : [];
  const seen = new Set<string>();
  const interests: string[] = [];
  for (const item of list) {
    const v = clean(item).slice(0, 30);
    if (v && !seen.has(v.toLowerCase())) {
      seen.add(v.toLowerCase());
      interests.push(v);
    }
  }
  if (interests.length > MAX_INTERESTS) {
    return { ok: false, error: `Choisissez au maximum ${MAX_INTERESTS} centres d’intérêt.` };
  }
  return { ok: true, value: { pseudo, age, city, bio, interests } };
}

export async function isPseudoTaken(pseudo: string, exceptUserId?: string) {
  const rows = await db
    .select({ userId: profiles.userId })
    .from(profiles)
    .where(sql`lower(${profiles.pseudo}) = lower(${pseudo})`)
    .limit(1);
  return rows.length > 0 && rows[0].userId !== exceptUserId;
}

export function toPublic(p: Profile, email?: string) {
  return {
    pseudo: p.pseudo,
    age: p.age,
    city: p.city,
    bio: p.bio,
    interests: p.interests,
    photoUrl: p.photoVersion ? `/api/photos/${encodeURIComponent(p.userId)}?v=${p.photoVersion}` : null,
    email,
    memberSince: p.createdAt,
  };
}

export const json = (data: unknown, status = 200) =>
  Response.json(data, { status, headers: { "Cache-Control": "no-store" } });

export const isUniqueViolation = (e: unknown) => {
  const err = e as { code?: string; cause?: { code?: string } };
  return err?.code === "23505" || err?.cause?.code === "23505";
};
