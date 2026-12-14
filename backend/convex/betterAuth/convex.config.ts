// Better Auth's tables, installed in this app (a "local install") so plugins can add their
// own: the MCP server's OAuth provider keeps clients, tokens and consents here.
import { defineComponent } from "convex/server";

const component = defineComponent("betterAuth");
export default component;
