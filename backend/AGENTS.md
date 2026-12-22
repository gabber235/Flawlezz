<!-- BEGIN:convex-agent-rules -->

## This is NOT the Convex you know

<!-- prettier-ignore -->
This version of Convex may differ from your training data: APIs, conventions and
recommended components may all have changed. Before writing any Convex code,
read `node_modules/convex/docs/what-to-use-when.md` first, then the relevant
guide in `node_modules/convex/docs/`. They match the installed version.

`node_modules/convex/docs/index.md` lists every page.

`npx convex dev` adds this block back if it's removed, so commit it with your
work.

<!-- To turn this off, run npx convex ai-files disable. -->
<!-- END:convex-agent-rules -->

## Tutor evals

After any change to how the tutor teaches or remembers (`convex/prompt.ts`, `convex/tools.ts`,
`convex/recall.ts`, `convex/notes.ts`, `convex/profile.ts`, `convex/ideas.ts`,
`convex/models.ts`), run the fast set and report its table with the change:
`secretspec run -- bun eval/run.ts fast` (about $2, two minutes). Run the full set before
switching any tutor model. See README.md, Evals.
