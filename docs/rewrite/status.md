# First Flutter lesson

Updated 21 December 2026 · [Product decisions and full roadmap](README.md)

**Milestone** — With the old desktop app closed, sign in on a phone, connect a model, answer a real question, leave during the reply and pick up the same lesson on another device. The answer should appear once, including after reconnecting.

## Now

| Work | Evidence needed for review |
| --- | --- |
| Flutter app and email sign-in | Run the app, sign in, reopen it, sign out and verify the next account sees none of the previous account's data. |
| Lesson interaction in Widgetbook | Type an answer, follow a streaming reply and look back at earlier turns on phone and desktop. Show the real text-only state before rich visuals arrive. |
| Recent lessons in Convex | A second device can discover the learner's lessons without a locally saved thread ID. Test ordering, pagination and isolation. |
| Convex Cloud development | Verify the deployment identity, email, storage and trial configuration. Record which checks only ran locally. |
| CI for the rewrite | Run backend and Flutter checks on GitHub-hosted Linux alongside the existing proof workflow. |

Each implementation has a separate PR targeting `rewrite/flutter`. Keep review and merge separate. Update this page at handoffs with the PR, what someone actually tried and what remains uncertain.

## Next

1. After sign-in, offer an invite or a personal provider key. Show the logging choice before a real lesson.
2. Connect the lesson presentation to Convex. Keep the draft and open notebook on the device. Convex owns saved turns, access and the in-flight reply. Reconcile a reconnect with saved messages before offering a retry.
3. Exercise the milestone on the Mac's iOS simulator and a desktop client. Check an expired session and an exhausted trial. Measure delay to the first visible words separately from the time to finish a turn.

## What we have proved

- Phase 0 established the Tape and Notebook design and tested the client, rendering and speech in prototypes.
- Phase 1 landed through [PR 69](https://github.com/gabber235/Flawlezz/pull/69). All 32 backend tests passed locally on the merged code. The learner app still needs an end-to-end cloud run.

## Blockers and decisions

- Namespace proof jobs timed out waiting for a runner. Verify the integration and account status before rerunning. Independent checks leave the original proof requirement intact.
- Cloud development access still needs confirmation. Local scripted lessons can exercise the client without model spend.
- The Mac has Flutter and Xcode. T3 reported no simulator devices and a missing agent-device installation. Use the simulator for this milestone. Real microphone and phone performance remain unmeasured.
- Paid evaluations are paused. Revisit tutor tone, memory, date handling and output limits with real traces when available and permitted. No passing baseline has been established.
- The first interaction uses typing while voice is in development. Preserve the stage and notebook design. Keep the existing app available until the replacement supports daily study.
