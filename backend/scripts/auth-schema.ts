// Better Auth's options for its CLI, which writes convex/betterAuth/schema.ts. It lives outside
// convex/ because Convex loads every file there, and the options need the deployment's
// settings. Regenerate after adding a plugin with tables, from backend/:
//   bunx auth@1.7 generate --config scripts/auth-schema.ts --output convex/betterAuth/schema.ts
import { betterAuth } from "better-auth";
import { createAuthOptions, tablesOnly } from "../convex/auth.ts";

export const auth = betterAuth(createAuthOptions({} as never, tablesOnly));
