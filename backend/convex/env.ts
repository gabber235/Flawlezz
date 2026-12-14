/** A deployment setting that must be set; set it with `bunx convex env set`. */
export function required(name: string): string {
	const value = process.env[name];
	if (!value) {
		throw new Error(`${name} is not set on this deployment`);
	}
	return value;
}
