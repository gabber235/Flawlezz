# Backend

The Convex deployment behind Flawlezz 2: sign in through Better Auth, each learner's own model keys, the tutor and its logs.

- **Sign in** ([convex/auth.ts](convex/auth.ts)): a 6 digit email code, Apple and Google. There are no passwords and no guest accounts; the first sign in creates the account. Apps sign in to Apple and Google natively and send the id token to `/api/auth/sign-in/social`. Every sign in returns a session token in the `set-auth-token` header, which the app keeps.
- **Signed in** ([convex/auth.ts](convex/auth.ts) `signedIn`): every learner call checks that the Better Auth session is still live, so signing out cuts off the app's Convex token at once.
- **Own keys** ([convex/keys.ts](convex/keys.ts)): `keys.save` seals a key with AES-256-GCM, bound to its owner and provider ([convex/seal.ts](convex/seal.ts)). `keys.list` returns only the provider and the last four characters. Only the backend unseals a key (`openKey`), when the tutor calls the model; no function returns it.

- **Tutor** ([convex/tutor.ts](convex/tutor.ts), [convex/prompt.ts](convex/prompt.ts)): one Agent component agent. Each turn opens the learner's key and picks the provider's default model ([convex/models.ts](convex/models.ts)): Anthropic `claude-sonnet-5-5`, OpenAI `gpt-6.2-sol`, Google `gemini-4-neon`, OpenRouter `anthropic/claude-sonnet-5.5`. A reply runs as a durable job: it is scheduled in the same transaction as the learner's message and runs again after a crash or deploy.
- **Lessons** ([convex/lessons.ts](convex/lessons.ts)): `start` (needs a key for the chosen provider), `send`, and `messages`, a page of saved messages plus the live reply's stream deltas, in the shape the Agent's clients expect. Only the lesson's owner can read or write it.
- **Logs** ([convex/logs.ts](convex/logs.ts), [convex/crons.ts](convex/crons.ts)): every model call of a lesson, as sent and received (request body, response, tokens), in a `logs` row plus a stored JSON file. Headers are left out, so no key is logged. `logs.kept` and `logs.keep` let a learner opt out; opting out stops new logs. A nightly job at 03:00 UTC copies logs older than `LOGS_LIVE_DAYS` (28) to R2 as `logs/<userId>/<day>/<logId>.json`, then deletes them here; a log is deleted only after R2 accepted it. `logs.forget` (internal, for account deletion) deletes an account's logs here and in R2.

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
| `RESEND_API_KEY`, `AUTH_EMAIL_FROM`           | Sends sign in codes. Locally `AUTH_LOG_CODES=1` writes them to the log instead                          |
| `APPLE_CLIENT_IDS`, `GOOGLE_CLIENT_IDS`       | Comma separated client ids (iOS bundle id, Android, web). Each provider turns on once set               |
| `TUTOR_SCRIPT`                                | `1` answers every turn with a scripted reply instead of a model, for tests and local runs without a key |
| `R2_ENDPOINT`, `R2_BUCKET`                    | The archive bucket: `https://<account>.r2.cloudflarestorage.com` and its name                           |
| `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`    | An R2 API token with object read and write on that bucket only                                          |
| `LOGS_LIVE_DAYS`                              | Days a log stays in Convex before the archive moves it; 28 when unset                                   |
| `APPLE_CLIENT_SECRET`, `GOOGLE_CLIENT_SECRET` | Only for a browser redirect flow; native id token sign in does not need them                            |

## Tests

- `bun test` runs [test/keys.test.ts](test/keys.test.ts), [test/lessons.test.ts](test/lessons.test.ts) and [test/logs.test.ts](test/logs.test.ts) (with R2 faked) on convex-test with both components and real sessions ([test/setup.ts](test/setup.ts)), no deployment needed.
- [test/sign-in.e2e.ts](test/sign-in.e2e.ts) signs in with an email code against a running local deployment: start it with `--tail-logs always > LOG` and `AUTH_LOG_CODES=1`, then `bun test/sign-in.e2e.ts LOG`.
- [test/lesson.e2e.ts](test/lesson.e2e.ts) runs a real lesson turn on a real key: `bun test/lesson.e2e.ts LOG openrouter OPENROUTER_API_KEY`, with the key in the environment (for example through `secretspec run`). It follows the reply's stream the way the app will. To try the archive locally, point the `R2_` settings at any S3 compatible server (SeaweedFS works), then `convex run logs:archive` with `LOGS_LIVE_DAYS=0`.
