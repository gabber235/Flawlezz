import { createApi } from "@convex-dev/better-auth";
import { createAuthOptions, tablesOnly } from "../auth.ts";
import schema from "./schema.ts";

export const {
	create,
	findOne,
	findMany,
	updateOne,
	updateMany,
	deleteOne,
	deleteMany,
	consumeOne,
	incrementOne,
} = createApi(schema, (ctx) => createAuthOptions(ctx, tablesOnly));
