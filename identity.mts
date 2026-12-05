import type { UserValidateEvent } from "@netlify/functions";
import { MIN_AGE, PSEUDO_RE, isPseudoTaken } from "../../lib/profile.js";

// Server-side safety net for signups made from the Élan form: refuses minors and
// duplicate pseudos even if someone bypasses the checks done in the browser.
export default {
  async userValidate(event: UserValidateEvent) {
    const meta = event.user.userMetadata ?? {};
    if (meta.age !== undefined) {
      const age = Number(meta.age);
      if (!Number.isInteger(age) || age < MIN_AGE) return event.deny();
    }
    if (typeof meta.pseudo === "string") {
      if (!PSEUDO_RE.test(meta.pseudo.trim())) return event.deny();
      try {
        if (await isPseudoTaken(meta.pseudo.trim())) return event.deny();
      } catch (e) {
        console.error("Pseudo check failed during signup", e);
      }
    }
  },
};
