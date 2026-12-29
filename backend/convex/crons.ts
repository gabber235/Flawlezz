import { cronJobs } from "convex/server";
import { internal } from "./_generated/api.js";

const crons = cronJobs();

// Moves logs older than LOGS_LIVE_DAYS from Convex to Cloudflare R2, at night in Europe.
crons.daily("archive logs", { hourUTC: 3 }, internal.logs.archive, {});

// Pictures that were uploaded and never sent.
crons.daily("sweep pictures", { hourUTC: 2 }, internal.pictures.sweep, {});

export default crons;
