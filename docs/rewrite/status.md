# First Flutter lesson

Updated 22 December 2026 · [Product decisions and full roadmap](README.md)

**Milestone** — With the old desktop app closed, sign in on a phone and connect a model. Ask the tutor for a shorter version of its suggestion, press Start, answer a question and leave during the reply. Pick up the same lesson on another device. The answer should appear once, including after reconnecting.

## Now

The sign-in, model connection, lesson, history and tutor home work below is merged into `rewrite/flutter`. On the combined code, all 61 app tests and the hosted backend and Flutter checks pass. The local end-to-end test also passes against the merged backend with a scripted tutor.

| Work | Verified so far | Still to check |
| --- | --- | --- |
| [Flutter sign-in · #74](https://github.com/gabber235/Flawlezz/pull/74) | Linux build passed. The Dart client verified a code against local Convex, restored the account in a fresh client, signed out and cleared a revoked credential after a 401. | The test used a logged code and mock storage. Check email delivery, native Keychain and account switching on the simulator. |
| [Model connection · #75](https://github.com/gabber235/Flawlezz/pull/75) | The Dart client saved a dummy key, redeemed a valid invite, rejected an invalid one and restored logging preferences against local Convex. A second account could not see the first account's data. | Secure storage was mocked. A real provider still needs to accept a key during a lesson. |
| [Lesson client · #77](https://github.com/gabber235/Flawlezz/pull/77) | 16 app tests passed. With a scripted tutor on local Convex, the Dart client recovered from a mid-reply disconnect and resumed the thread without duplicate turns. | The feed reads the latest 100 message rows. Trial selection used a mock. |
| [Lesson stage · #78](https://github.com/gabber235/Flawlezz/pull/78) | The app completed two turns against scripted local Convex. 30 app tests and 84 Widgetbook cases passed after trial error handling was added. The earlier [prototype](https://github.com/gabber235/Flawlezz/pull/73) was closed without merging. | Check recovery on the simulator and a real trial. Drafts are currently held in memory. |
| [History · #90](https://github.com/gabber235/Flawlezz/pull/90) and [recent lessons · #89](https://github.com/gabber235/Flawlezz/pull/89) | Two sessions for one learner reopened the same lesson on local Convex with the original payer and no new usage. A different learner could neither list nor open it. History stayed visible after 59 minutes away and gave way to a fresh home after 60. | Repeat across a simulator and desktop with cloud sign-in. |
| [Rewrite CI · #72](https://github.com/gabber235/Flawlezz/pull/72) | Backend, Flutter and Fearlezz checks run on GitHub-hosted runners. | Fearlezz often flags recordings of the old desktop app on PRs that do not touch it. Find out why the comparisons vary. |
| [Lesson recovery · #82](https://github.com/gabber235/Flawlezz/pull/82) | 40 app tests passed, including a cold restart and eight hours away. | Check native secure storage and suspended sockets on the simulator. |
| [Tutor home · #86](https://github.com/gabber235/Flawlezz/pull/86) | Flutter and #87 passed a local scripted run with a seeded proposal. One Start produced one lesson. The lesson resumed after 80 minutes away and after restart. Home kept the draft on a quick switch and refreshed at exactly 60 minutes. | Verify native storage, simulator behavior and a real tutor suggestion. |
| [Home conversations · #81](https://github.com/gabber235/Flawlezz/pull/81) and [Start · #87](https://github.com/gabber235/Flawlezz/pull/87) | Two simultaneous Starts produced one lesson and one usage record. [#89](https://github.com/gabber235/Flawlezz/pull/89) keeps internal notes out of previews. The [repeatable local test · #91](https://github.com/gabber235/Flawlezz/pull/91) passes against the merged backend and is still an open PR. | Verify a tutor-generated proposal. The local test seeds the proposal. |
| Convex Cloud | The merged backend runs in an EU development deployment. Signed-out identity returns no user. Key reads and admin access require authentication. | Configure email delivery, storage and hosted trials. Verify an authenticated cloud lesson. |

[Development setup · #79](https://github.com/gabber235/Flawlezz/pull/79) adds scripts to set up and check a development deployment without touching production.

## Next

1. Configure email delivery on the EU development deployment and verify cloud sign-in.
2. Exercise the milestone on the Mac's iOS simulator and a desktop client. Check an expired session and an exhausted trial. Measure delay to the first visible words separately from the time to finish a turn.

## What we have proved

- Phase 0 established the Tape and Notebook design and tested the client, rendering and speech in prototypes.
- Phase 1 landed through [PR 69](https://github.com/gabber235/Flawlezz/pull/69). All 32 backend tests passed locally on the merged code. The learner app still needs an end-to-end cloud run.

## Blockers and decisions

- Cloud sign-in needs a Resend sender and credential. Keep logged codes confined to local tests.
- The Mac has Flutter and Xcode. T3 reported no simulator devices and a missing agent-device installation. Use the simulator for this milestone. Real microphone and phone performance remain unmeasured.
- Paid evaluations are paused. Revisit tutor tone, memory, date handling and output limits with real traces when available and permitted. No passing baseline has been established.
- The first interaction uses typing while voice is in development. Preserve the stage and notebook design. Keep the existing app available until the replacement supports daily study.
