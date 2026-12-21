# First Flutter lesson

Updated 21 December 2026 · [Product decisions and full roadmap](README.md)

**Milestone** — With the old desktop app closed, sign in on a phone and connect a model. Ask the tutor for a shorter version of its suggestion, press Start, answer a question and leave during the reply. Pick up the same lesson on another device. The answer should appear once, including after reconnecting.

## Now

| Work | Verified so far | Still to check |
| --- | --- | --- |
| [Flutter sign-in · #74](https://github.com/gabber235/Flawlezz/pull/74) | Linux build passed. The Dart client verified a code against local Convex, restored the account in a fresh client, signed out and cleared a revoked credential after a 401. | The test used a logged code and mock storage. Check email delivery, native Keychain and account switching on the simulator. |
| [Model connection · #75](https://github.com/gabber235/Flawlezz/pull/75) | The Dart client saved a dummy key, redeemed a valid invite, rejected an invalid one and restored logging preferences against local Convex. A second account could not see the first account's data. | This builds on #74. Secure storage was mocked. A real provider still needs to accept a key during a lesson. |
| [Lesson client · #77](https://github.com/gabber235/Flawlezz/pull/77) | 16 app tests passed. With a scripted tutor on local Convex, the Dart client recovered from a mid-reply disconnect and resumed the thread without duplicate turns. | This builds on #75. The feed reads the latest 100 message rows. Trial selection used a mock. |
| [Lesson stage · #78](https://github.com/gabber235/Flawlezz/pull/78) | The app completed two turns against scripted local Convex. 30 app tests and 84 Widgetbook cases passed after trial error handling was added. The [prototype](https://github.com/gabber235/Flawlezz/pull/73) covers 17 turns on a narrow phone. | Check recovery on the simulator and a real trial. Drafts are currently held in memory. |
| [Recent lessons · #71](https://github.com/gabber235/Flawlezz/pull/71) | 41 backend tests passed, including ownership, ordering, pagination and retaining the first message of an older lesson. | The app must follow the cursor even after an empty page until the server reports completion. Test with two clients. |
| [Rewrite CI · #72](https://github.com/gabber235/Flawlezz/pull/72) | Both GitHub-hosted jobs passed. [#83](https://github.com/gabber235/Flawlezz/pull/83) restores Fearlezz configuration loading. [#84](https://github.com/gabber235/Flawlezz/pull/84) brings the local working stage to 10 of 11 passing against main. | Four reference mockups still fail lint. Namespace proof jobs remain pending. |
| [Lesson recovery · #82](https://github.com/gabber235/Flawlezz/pull/82) | 40 app tests passed, including a cold restart and eight hours away. | Check native secure storage and suspended sockets on the simulator. |
| [Tutor home · #86](https://github.com/gabber235/Flawlezz/pull/86) | Flutter and #87 passed a local scripted run with a seeded proposal. One Start produced one lesson. The lesson resumed after 80 minutes away and after restart. Home kept the draft on a quick switch and refreshed at exactly 60 minutes. | Verify native storage, simulator behavior and a real tutor suggestion. |
| [Home conversations · #81](https://github.com/gabber235/Flawlezz/pull/81) and [Start · #87](https://github.com/gabber235/Flawlezz/pull/87) | On local Convex, reconnecting preserved one greeting. Two simultaneous Starts on a seeded proposal produced one lesson, one tutor reply and one usage record. | [Draft #89](https://github.com/gabber235/Flawlezz/pull/89) combines #71 and #87. All 65 backend tests passed. Recent lessons use the agreed title and omit the hidden opening note. Verify the Flutter history view on two clients. |
| Convex Cloud | The merged backend runs in an EU development deployment. Signed-out identity returns no user. Key reads and admin access require authentication. | Configure email delivery, storage and hosted trials. Verify an authenticated cloud lesson. |

Review each PR separately. Dependent changes can build on an open PR before landing on `rewrite/flutter`.

## Next

1. Connect the home conversation to the lesson stage. One deliberate Start should open the agreed lesson once, without asking the learner to send the same request again.
2. Exercise the milestone on the Mac's iOS simulator and a desktop client. Check an expired session and an exhausted trial. Measure delay to the first visible words separately from the time to finish a turn.

## What we have proved

- Phase 0 established the Tape and Notebook design and tested the client, rendering and speech in prototypes.
- Phase 1 landed through [PR 69](https://github.com/gabber235/Flawlezz/pull/69). All 32 backend tests passed locally on the merged code. The learner app still needs an end-to-end cloud run.

## Blockers and decisions

- Namespace proof jobs timed out waiting for a runner. Verify the integration and account status before rerunning. Independent checks leave the original proof requirement intact.
- Cloud sign-in needs a Resend sender and credential. Keep logged codes confined to local tests.
- The Mac has Flutter and Xcode. T3 reported no simulator devices and a missing agent-device installation. Use the simulator for this milestone. Real microphone and phone performance remain unmeasured.
- Paid evaluations are paused. Revisit tutor tone, memory, date handling and output limits with real traces when available and permitted. No passing baseline has been established.
- The first interaction uses typing while voice is in development. Preserve the stage and notebook design. Keep the existing app available until the replacement supports daily study.
