# Backend

The Convex deployment behind Flawlezz 2: sign in through Better Auth and each learner's own model keys.

- **Sign in** ([convex/auth.ts](convex/auth.ts)): a 6 digit email code, Apple and Google. There are no passwords and no guest accounts; the first sign in creates the account. Apps sign in to Apple and Google natively and send the id token to `/api/auth/sign-in/social`. Every sign in returns a session token in the `set-auth-token` header, which the app keeps.
- **Own keys** ([convex/keys.ts](convex/keys.ts)): `keys.save` seals a key with AES-256-GCM, bound to its owner and provider ([convex/seal.ts](convex/seal.ts)). `keys.list` returns only the provider and the last four characters. Only the internal `keys.open` unseals a key, for a model call.

## Run locally

```sh
bun install
CONVEX_AGENT_MODE=anonymous bunx convex dev   # local deployment on 3210, HTTP on 3211, no account
```

Set once on the deployment with `bunx convex env set NAME value`:

| Name                                          | What                                                                                        |
| --------------------------------------------- | ------------------------------------------------------------------------------------------- |
| `BETTER_AUTH_SECRET`                          | Random secret that signs sessions                                                           |
| `KEYS_SECRET`                                 | 32 random bytes, base64: the key that seals own model keys. Losing it loses every saved key |
| `RESEND_API_KEY`, `AUTH_EMAIL_FROM`           | Sends sign in codes. Locally `AUTH_LOG_CODES=1` writes them to the log instead              |
| `APPLE_CLIENT_IDS`, `GOOGLE_CLIENT_IDS`       | Comma separated client ids (iOS bundle id, Android, web). Each provider turns on once set   |
| `APPLE_CLIENT_SECRET`, `GOOGLE_CLIENT_SECRET` | Only for a browser redirect flow; native id token sign in does not need them                |

## Tests

- `bun test` runs [test/keys.test.ts](test/keys.test.ts) on convex-test, no deployment needed.
- [test/sign-in.e2e.ts](test/sign-in.e2e.ts) signs in with an email code against a running local deployment: start it with `--tail-logs always > LOG` and `AUTH_LOG_CODES=1`, then `bun test/sign-in.e2e.ts LOG`.
