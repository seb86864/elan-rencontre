import type { Config } from "@netlify/functions";
import { PSEUDO_RE, isPseudoTaken, json } from "../../lib/profile.js";

// GET /api/pseudo?pseudo=xxx -> { available: boolean } (used by the signup form)
export default async (req: Request) => {
  const pseudo = (new URL(req.url).searchParams.get("pseudo") ?? "").trim();
  if (!PSEUDO_RE.test(pseudo)) return json({ available: false, valid: false });
  return json({ available: !(await isPseudoTaken(pseudo)), valid: true });
};

export const config: Config = { path: "/api/pseudo" };
