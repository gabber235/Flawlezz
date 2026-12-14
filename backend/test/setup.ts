// convex-test finds functions through module maps; Vite builds them with import.meta.glob,
// under Bun a glob over each folder does the same.
import { convexTest } from "convex-test";
import { components } from "../convex/_generated/api.js";
import schema from "../convex/schema.ts";

function globModules(dir: string, prefix: string, skip?: string) {
	const modules: Record<string, () => Promise<unknown>> = {};
	for (const file of new Bun.Glob("**/*.{ts,js}").scanSync(dir)) {
		if (skip && file.startsWith(skip)) continue;
		if (!(file.endsWith(".d.ts") || file.includes(".test."))) {
			modules[`${prefix}${file}`] = () => import(dir + file);
		}
	}
	return modules;
}

// Better Auth is installed in convex/betterAuth, as its own component.
const convexDir = new URL("../convex/", import.meta.url).pathname;
export const modules = globModules(convexDir, "../convex/", "betterAuth/");
const authModules = globModules(
	`${convexDir}betterAuth/`,
	"../convex/betterAuth/",
);

const componentDir = (pkg: string) =>
	Bun.resolveSync(`${pkg}/package.json`, import.meta.dir).replace(
		"package.json",
		"src/component/",
	);
const agentDir = componentDir("@convex-dev/agent");

/** A fresh backend with the Agent and Better Auth components. */
export async function testBackend() {
	const t = convexTest(schema, modules);
	t.registerComponent(
		"agent",
		(await import(`${agentDir}schema.ts`)).default,
		globModules(agentDir, "./component/"),
	);
	t.registerComponent(
		"betterAuth",
		(await import("../convex/betterAuth/schema.ts")).default,
		authModules,
	);
	return t;
}

type Backend = Awaited<ReturnType<typeof testBackend>>;

/**
 * A learner with a live Better Auth session, as the app is after sign in. Returns the
 * backend as that learner, their id, and a way to sign them out.
 */
export async function signIn(t: Backend, email: string) {
	const now = Date.now();
	const { userId, sessionId } = await t.run(async (ctx) => {
		const user = await ctx.runMutation(components.betterAuth.adapter.create, {
			input: {
				model: "user",
				data: {
					email,
					name: "",
					emailVerified: true,
					createdAt: now,
					updatedAt: now,
				},
			},
		});
		const session = await ctx.runMutation(
			components.betterAuth.adapter.create,
			{
				input: {
					model: "session",
					data: {
						userId: user._id,
						token: crypto.randomUUID(),
						expiresAt: now + 3_600_000,
						createdAt: now,
						updatedAt: now,
					},
				},
			},
		);
		return { userId: user._id as string, sessionId: session._id as string };
	});
	return {
		as: t.withIdentity({ subject: userId, sessionId }),
		userId,
		signOut: () =>
			t.run((ctx) =>
				ctx.runMutation(components.betterAuth.adapter.deleteOne, {
					input: {
						model: "session",
						where: [{ field: "_id", value: sessionId }],
					},
				}),
			),
	};
}
