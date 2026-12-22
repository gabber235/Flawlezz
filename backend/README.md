# Backend

The Convex deployment behind Flawlezz 2: sign in through Better Auth, each learner's own model keys, the tutor, its memory and its logs.

- **Sign in** ([convex/auth.ts](convex/auth.ts)): a 6 digit email code, Apple and Google. There are no passwords and no guest accounts; the first sign in creates the account. Apps sign in to Apple and Google natively and send the id token to `/api/auth/sign-in/social`. Every sign in returns a session token in the `set-auth-token` header, which the app keeps.
- **Signed in** ([convex/auth.ts](convex/auth.ts) `signedIn`): every learner call checks that the Better Auth session is still live, so signing out cuts off the app's Convex token at once.
- **Own keys** ([convex/keys.ts](convex/keys.ts)): `keys.save` seals a key with AES-256-GCM, bound to its owner and provider ([convex/seal.ts](convex/seal.ts)). `keys.list` returns only the provider and the last four characters. Only the backend unseals a key (`openKey`), when the tutor calls the model; no function returns it.

- **Tutor** ([convex/tutor.ts](convex/tutor.ts), [convex/prompt.ts](convex/prompt.ts)): one Agent component agent. Each turn opens the learner's key and picks the provider's default model ([convex/models.ts](convex/models.ts)): Anthropic `claude-sonnet-5-5`, OpenAI `gpt-6.2-sol`, Google `gemini-4-neon`, OpenRouter `anthropic/claude-sonnet-5.5`. A reply runs as a durable job: it is scheduled in the same transaction as the learner's message and runs again after a crash or deploy.
- **Lessons** ([convex/lessons.ts](convex/lessons.ts)): `start` (needs a key for the chosen provider), `send`, and `messages`, a page of saved messages plus the live reply's stream deltas, in the shape the Agent's clients expect. Only the lesson's owner can read or write it. A message nobody can pay for (the key is gone, the trial ended or is spent) is refused before it is saved. When a reply failed, `retry({ threadId })` has the tutor answer again without the learner repeating themselves: true when a reply is on its way, false when there is nothing to answer, and refused with the same reasons as `send`.
- **Questions** ([convex/shown.ts](convex/shown.ts)). The tutor can end a lesson turn with `ask_question` for a choice, an ordering or a number. Read the assistant row’s `text` and optional `question` together. The text may be empty. For older clients `parts` also spells out the question. Home and lesson streams show activity labels and omit tool arguments, tool results and reasoning. Send any answer as ordinary text.
- **Library** ([convex/materials.ts](convex/materials.ts)). A learner can `create`, `list`, `get`, `remove` and `study` their own text. The client generates a fresh `saveKey` per draft and `launchKey` per lesson and reuses them on retry. Only the title appears in History. Each lesson keeps the full source in its hidden opening note even after removal from the Library. The note stays in the model context as the conversation grows. Logs can retain the material.
- **Home chat** ([convex/home.ts](convex/home.ts), [convex/conversations.ts](convex/conversations.ts)): where the learner lands between lessons. `home.open({ visitKey, provider })` starts a visit: a fresh thread whose first turn is the tutor's greeting and proposed next step, built from a hidden note of the profile, notes, due ideas and how recent lessons and the last visit ended. The app makes a new `visitKey` each time the learner comes to the home screen on purpose and sends the same one again to resume, so a reconnect gets the same visit with no second greeting or charge; the server never expires a visit. `home.send`, `home.retry` and `home.messages` work as in lessons (the note is left out). The tutor's `propose_next` tool keeps one pick and at most two alternatives, read with `home.next` under a `proposalId` that changes each time it proposes again. Start is `home.startLesson({ threadId, proposalId })`, pressed by the learner only: it makes a new lesson on the visit's key or trial whose tutor speaks first, from a hidden app note of the agreed pick (title, why, minutes, scope) and nothing of the home chat. The same Start again (a double tap or a retry) returns the same lesson with no second reply or charge; a replaced or unknown proposal is refused with "Proposal changed". Such a lesson is listed in `lessons.list` from the moment of Start, under the agreed title, and its hidden note is never read as something the learner said. Visits are not lessons: they have their own table, and the home chat has no `grade` tool. Lessons and visits share one lookup by thread (`conversations.byThread`), so both are paid, metered, logged and budgeted the same way.
- **Memory** ([convex/notes.ts](convex/notes.ts), [convex/recall.ts](convex/recall.ts), [convex/tools.ts](convex/tools.ts)): the tutor keeps short notes per key with its `remember` and `forget` tools; the learner reads and fixes them with `notes.list`, `notes.save` and `notes.remove`. Before each reply a word search and an exact meaning search find candidate notes, fused by rank; a cheap judge keeps at most 3, which go after the learner's message. Every later turn puts the same notes after that message again, so the context does not change and a note still in context is not recalled twice. The tutor's `recall` tool searches all notes.
- **Helpers** ([convex/models.ts](convex/models.ts) `helperModels`): the judge and the embedding model run on the key that pays for the lesson: Haiku 5.5 and bge-m3 on OpenRouter, Haiku 5.5 on Anthropic (word search only: Anthropic has no embedding model), GPT 6.1 Terra and text-embedding-3-small on OpenAI, Gemini 3.8 Flash and gemini-embedding-2 on Google. `profile.setHelpers` turns them off for a learner's own key: no notes come by themselves, and `recall` searches by words only.
- **Profile** ([convex/profile.ts](convex/profile.ts)): goal and exam date, set by the learner or the tutor's `update_profile`, at the end of the tutor's instructions.
- **Knowledge strength** ([convex/ideas.ts](convex/ideas.ts)): the tutor grades each answer about an idea (again, hard, good, easy) with its `grade` tool; FSRS-7 turns grades into a strength and a due date (`ideas.list`). Every grade is kept in `reviews` for fitting FSRS to a learner later.
- **Trials** ([convex/trials.ts](convex/trials.ts)): free trials on our key, by invite only. An admin makes an invite with a budget and a length (`trials.createInvite`, through the MCP server); its code (FLZ-XXXX-XXXX-XXXX) is shown once and only its hash is kept. A learner redeems it with `trials.redeem`, sees it with `trials.mine`, and starts trial lessons with `lessons.start({ provider: "trial" })`. Trial lessons and their memory helpers run on `HOSTED_OPENROUTER_API_KEY` with Sonnet 5.5; a trial that ended or spent its budget takes no more messages.
- **Usage** ([convex/usage.ts](convex/usage.ts)): every model call's tokens and, on OpenRouter, its cost (OpenRouter's charge plus what the provider charged a key we bring), kept whether or not the learner opted out of logs: it holds no lesson content. A trial call's cost is added to the trial; one without a reported cost is charged at Sonnet 5.5's price.
- **Logs** ([convex/logs.ts](convex/logs.ts), [convex/crons.ts](convex/crons.ts)): every model call of a lesson, as sent and received (request body, response, tokens), in a `logs` row plus a stored JSON file. Headers are left out, so no key is logged. `logs.kept` and `logs.keep` let a learner opt out; opting out stops new logs. A nightly job at 03:00 UTC copies logs older than `LOGS_LIVE_DAYS` (28) to R2 as `logs/<userId>/<day>/<logId>.json`, then deletes them here; a log is deleted only after R2 accepted it. `logs.forget` (internal, for account deletion) deletes an account's logs here and in R2.
- **MCP server** ([convex/mcp.ts](convex/mcp.ts), [convex/admin.ts](convex/admin.ts)): runs Flawlezz from an MCP client at `<site>/mcp`. The client registers itself and signs in over OAuth 2.1 with a Flawlezz account, on our own sign in and consent pages ([convex/mcpPages.ts](convex/mcpPages.ts)); only verified accounts listed in `ADMIN_EMAILS` get tools, anyone else gets 403. Tools: `create_invite`, `list_invites`, `revoke_invite`, `list_trials`, `change_trial`, `usage`, `find_learner`, and, for learners who keep logs, `read_lesson`, `list_logs` and `read_log`. Every call is recorded in `mcpCalls` with who made it. It never reads stored keys and cannot delete accounts. Better Auth is installed in [convex/betterAuth](convex/betterAuth) as a local component, for the OAuth tables; after changing its plugins regenerate the schema with `bunx auth@1.7 generate --config scripts/auth-schema.ts --output convex/betterAuth/schema.ts`.

## Run locally

```sh
bun install
CONVEX_AGENT_MODE=anonymous bunx convex dev   # local deployment on 3210, HTTP on 3211, no account
```

Set once on the deployment with `bunx convex env set NAME value`:

| Name                                          | What                                                                                                    |
| --------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| `BETTER_AUTH_SECRET`                          | Random secret that signs sessions                                                                       |
| `KEYS_SECRET`                                 | 32 random bytes, base64: the key that seals own model keys. Losing it loses every saved key             |
| `RESEND_API_KEY`, `AUTH_EMAIL_FROM`           | Sends sign in codes. Locally `AUTH_LOG_CODES=1` writes them to the log instead (see Sign in codes)      |
| `APPLE_CLIENT_IDS`, `GOOGLE_CLIENT_IDS`       | Comma separated client ids (iOS bundle id, Android, web). Each provider turns on once set               |
| `TUTOR_SCRIPT`                                | `1` answers every turn with a scripted reply instead of a model, for tests and local runs without a key |
| `R2_ENDPOINT`, `R2_BUCKET`                    | The archive bucket: `https://<account>.r2.cloudflarestorage.com` and its name                           |
| `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`    | An R2 API token with object read and write on that bucket only                                          |
| `HOSTED_OPENROUTER_API_KEY`                   | Our OpenRouter key for trial lessons. Keep it separate from any key used elsewhere                      |
| `ADMIN_EMAILS`                                | Comma separated emails of the admins the MCP server serves; each must sign in with that email           |
| `LOGS_LIVE_DAYS`                              | Days a log stays in Convex before the archive moves it; 28 when unset                                   |
| `APPLE_CLIENT_SECRET`, `GOOGLE_CLIENT_SECRET` | Only for a browser redirect flow; native id token sign in does not need them                            |

## Dev deployment

Run `bun test test/target.test.ts test/email.test.ts` from `backend` to check the production guard and local email logging rules without connecting to a deployment.

Two scripts set up and check a dev deployment, local or on Convex Cloud. Neither prints a setting's value, calls a model or sends email.

```sh
bun scripts/dev-setup.ts            # what it would set (dry run)
bun scripts/dev-setup.ts --apply    # set it
bun scripts/dev-check.ts            # check it (--no-sign-in skips the sign in)
```

- **Target** ([scripts/target.ts](scripts/target.ts)): `CONVEX_DEPLOY_KEY` when set, otherwise `.env.local` (written by `bunx convex dev`). Only a local deployment or a cloud dev deployment passes. Every Convex selection variable in the shell (`CONVEX_DEPLOYMENT`, a deploy key, self-hosted settings) is dropped before the CLI runs, and a cloud target from `.env.local` is passed as `--deployment <name>`, so nothing else can redirect the CLI. A self-hosted setting in `.env.local` stops the scripts. Local URLs must be loopback; cloud URLs must be the deployment's own, `<name>[.<region>].convex.cloud` and `.convex.site` in the same region. With a deploy key, `.env.local` URLs count only when that file names the same deployment; otherwise set `CONVEX_URL` and `CONVEX_SITE_URL` for a deployment outside the default region.
- **Setup** ([scripts/dev-setup.ts](scripts/dev-setup.ts)) sets only settings that are absent, so it never replaces one: fresh random `BETTER_AUTH_SECRET` and `KEYS_SECRET`, and, on a local deployment only, `AUTH_LOG_CODES=1` when no Resend key is set. It lists what it leaves for the developer: the email sender, the R2 archive (give a dev deployment its own bucket, not production's), `HOSTED_OPENROUTER_API_KEY`, `ADMIN_EMAILS`, Apple and Google.
- **Check** ([scripts/dev-check.ts](scripts/dev-check.ts)): the required settings are set and each group is whole; there is an email sender (on the cloud only Resend counts, and `AUTH_LOG_CODES` there fails the check); Better Auth answers; MCP discovery names the deployment's site; `/mcp` refuses a caller without a token; a signed out client has no user. On a local deployment with codes in the log it also runs [test/sign-in.e2e.ts](test/sign-in.e2e.ts), reading the code from `convex logs`; that makes a throwaway `@example.test` account. Sign in is rate limited per IP, so wait a minute between runs. It never runs sign in on the cloud.
- **Cloud**: the `flutter` dev deployment is `moonlit-swan-742` in eu-west-1. With a CLI login, point `.env.local` at it (`CONVEX_DEPLOYMENT=dev:moonlit-swan-742`, `CONVEX_URL=https://moonlit-swan-742.eu-west-1.convex.cloud`, `CONVEX_SITE_URL=https://moonlit-swan-742.eu-west-1.convex.site`) and run the same commands. With a dev deploy key in 1Password instead: `secretspec run --reason "check the dev deployment" -- bun scripts/dev-check.ts`.

### Email for a cloud dev deployment

A cloud deployment sends codes only through Resend. The developer keeps the two settings in 1Password through SecretSpec (`RESEND_API_KEY`, `AUTH_EMAIL_FROM` in [secretspec.toml](../secretspec.toml)). `secretspec set` asks for the value at a prompt, so it stays out of the shell history:

```sh
export SECRETSPEC_PROVIDER=onepassword://Seamlezz   # the devenv shell sets this already
secretspec set RESEND_API_KEY --reason "store the Flawlezz Resend key"
secretspec set AUTH_EMAIL_FROM --reason "store the Flawlezz code sender"
```

Then pipe each one to the dev deployment, named explicitly, with every ambient selection variable dropped, so no value is printed or lands on another deployment:

```sh
for name in RESEND_API_KEY AUTH_EMAIL_FROM; do
  secretspec get "$name" --reason "set $name on the dev deployment" |
    env -u CONVEX_DEPLOYMENT -u CONVEX_DEPLOY_KEY -u CONVEX_SELF_HOSTED_URL -u CONVEX_SELF_HOSTED_ADMIN_KEY \
      bunx convex env set "$name" --deployment moonlit-swan-742
done
bun scripts/dev-check.ts --no-sign-in   # email sender: Resend
```

`secretspec get` prints the value with no trailing newline, and `convex env set` drops one trailing newline from what it reads, so the deployment keeps the exact value (checked on a local deployment with a dummy value). `convex env get` adds a newline when it prints.

Once Resend is set, sign in on that deployment sends real email; the check does not run sign in there.

### Sign in codes

[convex/email.ts](convex/email.ts) sends a code through Resend whenever `RESEND_API_KEY` and `AUTH_EMAIL_FROM` are set. Without them it writes the code to the log only when `AUTH_LOG_CODES` is exactly `1` _and_ the deployment is confirmed local: both `CONVEX_CLOUD_URL` and `CONVEX_SITE_URL`, which the Convex runtime sets, must be plain http on a loopback address. A cloud URL, a missing one or one it cannot read refuses the code instead of logging it. Request headers play no part. A deployment admin can override those two URLs for a custom domain, which is no more than the same admin could do with any other setting.

## Evals

[eval/](eval) plays simulated learners against the real tutor and has two judges score every lesson. Each lesson runs on its own in-process backend with the tutor, its tools and memory as deployed, on `OPENROUTER_API_KEY`.

- **Learners** ([eval/learners.ts](eval/learners.ts)): 40 hand written cards over many subjects and five languages: who the learner is, what they really know and get wrong, how they write (some as raw speech transcripts) and how each lesson opens. Cards with two openings are returning learners, to test memory across lessons. Six cards form the fast set. Once lessons are logged, cards will be seeded from them.
- **Simulated learner** ([eval/learner.ts](eval/learner.ts)): Sonnet 5.5 plays the card, keeps its mistakes and habits, and ends the lesson when that learner would.
- **Judges** ([eval/judge.ts](eval/judge.ts)): Opus 5.5 and GPT Astra 6.3 each read the transcript with every tool call, the ground truth and the memory at the end. They score tone, probing, content, tools and notes from 1 to 5, and list hard fails with quotes: asking the learner to rate their own knowledge, praise or talking down, a wrong fact.
- **Gate**: a run fails on a hard fail both judges found in the same lesson, or when a dimension's mean drops more than 0.5 below the set's baseline in `eval/baseline.json` (written by `--save-baseline`; none yet). A hard fail only one judge found is printed as a warning.

```sh
secretspec run -- bun eval/run.ts fast                     # after a prompt, tool or memory change (about $2)
secretspec run -- bun eval/run.ts full                     # before a model switch (about $12)
secretspec run -- bun eval/run.ts full --model openai/gpt-6.2-sol   # a candidate tutor model, by OpenRouter id
secretspec run -- bun eval/run.ts fast --save-baseline     # keep this run's means as the set's baseline
```

Every run is saved with its transcripts and verdicts in `eval/runs/` (not committed). `--only a,b` plays some cards; `--parallel n` sets how many play at once (3). OpenRouter holds credit for each call's largest possible answer, so a low balance fails calls before the money is spent.

## Tests

- `bun test` runs [test/keys.test.ts](test/keys.test.ts), [test/lessons.test.ts](test/lessons.test.ts), [test/home.test.ts](test/home.test.ts), [test/start.test.ts](test/start.test.ts), [test/retry.test.ts](test/retry.test.ts), [test/recents.test.ts](test/recents.test.ts), [test/memory.test.ts](test/memory.test.ts), [test/trials.test.ts](test/trials.test.ts), [test/admin.test.ts](test/admin.test.ts) and [test/logs.test.ts](test/logs.test.ts) (with R2 faked) on convex-test with both components and real sessions ([test/setup.ts](test/setup.ts)), no deployment needed.
- The scripted tutor ([convex/scripted.ts](convex/scripted.ts), `TUTOR_SCRIPT=1`) replaces only the model, so its proposals go through the real `propose_next` tool. As a home visit opens it proposes "Router entries", 20 minutes, with one alternative. A message that names minutes ("Make it 5 minutes") gets the same step at that length, under a new `proposalId`; any other message leaves the proposal as it is. In a lesson, messages containing “choice question”, “order question” or “number question” exercise the real question tool. Other messages get the standard scripted reply.
- [test/sign-in.e2e.ts](test/sign-in.e2e.ts) signs in with an email code against a running local deployment: start it with `--tail-logs always > LOG` and `AUTH_LOG_CODES=1`, then `bun test/sign-in.e2e.ts LOG`.
- [test/lesson.e2e.ts](test/lesson.e2e.ts) runs a real lesson turn on a real key: `bun test/lesson.e2e.ts LOG openrouter OPENROUTER_API_KEY`, with the key in the environment (for example through `secretspec run`). It follows the reply's stream the way the app will. To try the archive locally, point the `R2_` settings at any S3 compatible server (SeaweedFS works), then `convex run logs:archive` with `LOGS_LIVE_DAYS=0`.
- [test/home.e2e.ts](test/home.e2e.ts) opens a home visit with the scripted tutor (`TUTOR_SCRIPT=1`, `AUTH_LOG_CODES=1`, no key or model): the greeting shows without the opening note, the same visit key finds the same visit with no second greeting, and the greeting proposed a step. `bun test/home.e2e.ts LOG`; `CONVEX_URL` and `CONVEX_SITE_URL` point it at another local deployment.
- [test/start.e2e.ts](test/start.e2e.ts) starts a lesson from a home proposal with the scripted tutor, set up the same way: the tutor proposes 20 minutes, the learner asks for 5, and Start on the revised plan, pressed twice at once and once more, makes one lesson that opens on one tutor reply. `bun test/start.e2e.ts LOG`.
- [test/memory.e2e.ts](test/memory.e2e.ts) runs three real turns with notes, then prints the notes, profile and graded ideas: `bun test/memory.e2e.ts LOG openrouter OPENROUTER_API_KEY`.
- [test/trial.e2e.ts](test/trial.e2e.ts) redeems an invite and runs a trial turn on our key, then shows what the trial was charged: `bun test/trial.e2e.ts LOG <code>`, with a code from `convex run trials:createInvite`.
- [test/mcp.e2e.ts](test/mcp.e2e.ts) runs the MCP client's whole OAuth flow as an admin, calls the tools, then checks a learner gets 403: set `ADMIN_EMAILS=mcp-admin@example.test` and `AUTH_LOG_CODES=1`, then `bun test/mcp.e2e.ts LOG`. Sign in is rate limited per address, so wait a minute between runs.
