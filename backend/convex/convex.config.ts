import agent from "@convex-dev/agent/convex.config";
import { defineApp } from "convex/server";
import betterAuth from "./betterAuth/convex.config.ts";

const app = defineApp();
app.use(betterAuth);
app.use(agent);

export default app;
