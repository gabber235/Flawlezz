import { afterEach, describe, expect, test } from "bun:test";
import { api, components, internal } from "../convex/_generated/api.js";
import { signIn, testBackend } from "./setup.ts";

afterEach(() => {
	delete process.env.ADMIN_EMAILS;
});

describe("admins", () => {
	test("only verified accounts listed in ADMIN_EMAILS are admins", async () => {
		const t = await testBackend();
		process.env.ADMIN_EMAILS = " Ada@Example.test , cy@example.test";
		const ada = await signIn(t, "ada@example.test");
		const bo = await signIn(t, "bo@example.test");
		const cy = await t.run(async (ctx) => {
			const user = await ctx.runMutation(components.betterAuth.adapter.create, {
				input: {
					model: "user",
					data: {
						email: "cy@example.test",
						name: "",
						emailVerified: false,
						createdAt: Date.now(),
						updatedAt: Date.now(),
					},
				},
			});
			return user._id as string;
		});

		const adminFor = (userId: string) =>
			t.query(internal.admin.adminFor, { userId });
		expect(await adminFor(ada.userId)).toEqual({ email: "ada@example.test" });
		expect(await adminFor(bo.userId)).toBeNull();
		expect(await adminFor(cy)).toBeNull();
		expect(await adminFor("nobody")).toBeNull();

		delete process.env.ADMIN_EMAILS;
		expect(await adminFor(ada.userId)).toBeNull();
	});

	test("an admin reads a lesson only when its learner keeps logs", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await t.run((ctx) =>
			ctx.db.insert("lessons", {
				userId: ada.userId,
				threadId: "thread-1",
				provider: "openrouter",
			}),
		);

		const access = () =>
			t.query(internal.admin.lessonAccess, { threadId: "thread-1" });
		expect(await access()).toEqual({ userId: ada.userId, logsKept: true });
		expect(
			await t.query(internal.admin.lessonAccess, { threadId: "other" }),
		).toBeNull();

		await ada.as.mutation(api.logs.keep, { on: false });
		expect(await access()).toEqual({ userId: ada.userId, logsKept: false });
		const found = await t.query(internal.admin.learner, {
			email: " ADA@example.test ",
		});
		expect(found).toMatchObject({
			userId: ada.userId,
			logsKept: false,
			trial: null,
			lessons: [{ threadId: "thread-1", provider: "openrouter", trial: false }],
		});
		expect(
			await t.query(internal.admin.learner, { email: "nobody@example.test" }),
		).toBeNull();
	});
});
