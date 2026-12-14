import { cronJobs } from "convex/server";
import { internal } from "./_generated/api.js";

const crons = cronJobs();

// Moves logs older than LOGS_LIVE_DAYS from Convex to Cloudflare R2, at night in Europe.
crons.daily("archive logs", { hourUTC: 3 }, internal.logs.archive, {});

export default crons;
