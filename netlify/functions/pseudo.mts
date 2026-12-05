import type { Config } from "@netlify/functions";
import { PSEUDO_RE, isPseudoTaken, json } from "../../lib/profile.js";

export default async (req: Request) => {
  const pseudo = new URL(req.url).searchParams.get("pseudo")?.trim() ?? "";

  if (!PSEUDO_RE.test(pseudo)) {
    return json({ available: false, error: "Pseudo invalide" }, 400);
  }

  try {
    const taken = await isPseudoTaken(pseudo);
    return json({ available: !taken });
  } catch {
    return json({ error: "Erreur de vérification" }, 500);
  }
};

export const config: Config = {
  path: "/api/pseudo",
};
