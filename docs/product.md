# Flawlezz product decisions

Updated 25 December 2026. This is the intended experience for the Flutter app. [Teaching](teaching.md) defines how the tutor works with a learner. [Engineering](rewrite/README.md) covers the platform and experiments. For what actually works, see the [app guide](../app/README.md) and [dated verification results](rewrite/status.md).

One tutor follows the learner across subjects and devices. A learner can bring six lectures and an exam date, a photo they want help interpreting, or just a question. They can stop after one useful encounter. They never have to organize a course before they can learn.

Give the tutor a rich [shared collection of building blocks](#a-shared-collection-that-keeps-improving) it can combine across subjects. A flashcard exercise, a spoken roleplay or a simulation can emerge naturally from the conversation. The learner should never need to choose a teaching method before getting started.

## Where the learner goes

**Tutor** is home. Open with a conversation. A returning learner might have an exam coming up and still want to explore something entirely different today. Wait for a direction or a request for a recommendation. Then use the context to decide whether to check in, ask one ungraded question that would change the starting point, or propose a focused lesson. Leave teaching, practice and assessment to the lesson. The learner can correct a memory or change how the tutor teaches here.

Compose the conversation with emphasis, equations, expandable details, suggestions and short replies where useful. Let one bird follow the current exchange. Keep previous messages still as new ones appear. Reply buttons can adjust a plan. They must never give away an answer.

**Lesson** opens when the learner accepts the proposal. Give a clear outcome, scope and approximate duration. Offer up to two alternatives when useful. Let the conversation give way to a shared surface with the same tutor. Carry the agreed starting point across. A revised proposal replaces the previous one. Retrying Start must resume the same lesson without a second charge. See [lesson length, adaptation and closure](teaching.md#one-outcome-at-a-time).

**Notebook** holds history, materials and editable memories. Library is a way to browse sources. Progress is visible on the knowledge map and in evidence from lessons. Neither needs another top-level destination. The learner asks the tutor to [bring back a past environment](#bringing-back-a-past-environment). Keep interactive environments out of Notebook navigation.

### Arriving and returning

- Keep sign-in, email verification and setup visually connected. Offer an offline sample without requiring an account. Explain logging choices where the learner makes them.
- Resume an active lesson first. With no usable connection, offer an invite or personal key. With one, go straight to Tutor. With several, honor a saved choice or ask which to use.
- Put the active connection and hosted balance beside Flawlezz. Open a dropdown to inspect credit or switch. Manage existing connections in focused settings, separate from first-time setup. The way back always returns to the open chat and draft, even after its connection is removed. Notebook sits opposite as a quiet icon. Attach material from the composer.
- Preserve the current conversation and draft on a quick switch. After an hour away from home, start a fresh conversation with history available. Only time in the background counts. An unfinished lesson survives a long absence and a restart. Finishing a lesson also ends the conversation that planned it, so Home opens fresh. Leaving without finishing keeps both, and Home offers the lesson again.

### Names the learner sees

Use one name for each thing: **lesson**, **page** for one exchange in it, **desk** for the shared workspace, **drawing** for work on the desk, **Notebook** for past work, **text** for something saved in the Library, **idea** for something to review, **note** for something in Memory, **connection** for how the tutor is paid for, and **study credit** for credit from an invite. Avoid canvas, turn, session, provider, material as a countable item and allowance in the app.

## What carries over

| The tutor keeps track of    | What it means for the learner                                                                                                                                                        |
| --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| One connected knowledge map | Subjects are views over shared concepts, skills, prerequisites and evidence. A binary arithmetic skill learned in networking can help in computer architecture.                      |
| Separate goals              | Each goal has its own scope, desired depth and any deadline or exam format. A homelab question adds no work to Friday's exam. Ending a goal preserves what the learner demonstrated. |
| Sources                     | The tutor can point back to the relevant slide, passage, image or web source across multiple files.                                                                                  |
| Personal memory             | The learner can inspect, correct and remove facts and preferences. The tutor revises its ideas about what helps as it observes the learner.                                          |

Goals can emerge through conversation. A passing curiosity can stay a single lesson. A request to prepare for an exam can span many lessons.

**Initiative stays within the visit.** The tutor may suggest a next step using elapsed time and earlier work when the learner returns. Work requested during the visit, such as reading agreed material, can finish. Autonomous overnight lesson preparation, unsolicited reminders, scheduled outreach and rearranging a study plan while the learner is away are out of scope.

## What happens to an upload

Give the tutor tools to inspect, retrieve and integrate material selectively. Start with the learner's intent and a small look at the content. Saving a source, indexing it deeply, including it in a goal and crediting the learner with understanding are separate decisions.

- For “what's going on in this picture?”, inspect the picture for this exchange. Leave the map and study plan alone.
- For “use this textbook for background”, keep it available for reference. Read relevant sections as needed.
- For “these six presentations are on Friday's exam”, compare them with one another and the existing map. Integrate the relevant slides, reuse prior work and identify what the exam adds.

The tutor can revisit a decision or treat chapters differently. Ask a short question when ambiguity would materially change the work. Avoid an import questionnaire and automatic deep processing of every attachment. The same discretion applies to photos from the camera, shared files and folders. Support studying from conversation or web sources without uploading a file.

### Reconcile with what already exists

Look for the same idea under other names, similar names with different meanings, new applications, missing prerequisites and conflicting sources. Attach references to existing ideas where appropriate. Allow concepts to merge, split or acquire different relationships while preserving their sources and the learner's history. Make mistaken changes reversible.

For example, a new deck might separate interpreting a subnet mask from designing an address plan. Keep the learner's earlier mask calculations attached to the ability they demonstrated. Leave design untested until there is evidence. A new source alone can neither establish mastery nor erase it.

## The shared teaching surface

**The whole lesson shares one canvas.** Tutor writing, questions, learner replies and drawings belong directly on that surface at every screen size. Open Notebook only when the learner asks to look back. The tutor and learner can both place, rearrange and connect things. A learner can move across the surface, draw beside an experiment and try a second version while keeping the first within reach. The [Conversation in Scene prototype](rewrite/design/lesson-conversation.html) illustrates how a learner can point at a moment, ask a question and see the answer unfold in the same experiment.

Use simple, recognizable objects. A laptop needs enough detail to suggest what it does. Leave space for the learner to draw the relationships. Keep controls such as a packet sender or a playback key beside the work they affect. Let the learner move those controls too.

The [shared desk](rewrite/design/shared-desk.html) is the design direction for lessons. Let the tutor put relevant objects within reach and let the learner pick them up, draw freely and explore beyond the initial setup. The shelf layout, gestures and control names remain open. A conversation may need very little on the canvas until someone wants to capture a phrase, point something out or compare two attempts.

Anchor the question to the work. Pan and zoom the tutor’s writing together with the drawing. Keep line breaks stable and let the learner fit everything back into view in one action. Show where objects can connect before the learner starts dragging. Give a clear preview of the intended connection and make an accidental edit easy to undo.

Small changes happen in place. When the tutor proposes a substantially different setup, keep the earlier attempt intact and move together to a working copy beside it. The learner can also start a comparison. At the end, pull back to show the work the learner actually made. Let them return to any attempt.

Give the tutor's words a clear place in the scene, with room for an actual question, an explanation, emphasis and maths. Speech and readable text can accompany the same action. When space is tight, keep the relevant objects visible while the learner reads or listens.

The learner can combine words with a gesture, a sketch or a reference to a particular moment. Keep their contribution recognizable through the reply. Make the tutor's interpretation visible and easy to correct. If the learner points halfway along a path and asks “why here?”, identify that instant in the reply and show it on the path. See [responding in the scene](teaching.md#responding-in-the-scene).

**Who leads can change within a single problem.** Both people can compose and manipulate the surface. During an explanation the tutor can take the lead, choose a representation and reveal details as it speaks. When the learner is reasoning or demonstrating understanding, give them room to construct, change and test their own account.

Decide [how much to supply](teaching.md#productive-struggle) separately from who leads the next action. The tutor might provide only a few objects to build with, or present a fully worked-out situation for the learner to investigate. The learner can take the lead in either case. A request to see a demonstration can shift the lead back to the tutor without losing the learner's work.

The learner and tutor can both start something new on the surface, even midway through an explanation. The learner can sketch, speak, point, write and connect objects to express an idea the tutor did not anticipate. If the learner draws three circles and calls them servers, the tutor can turn them into editable servers. Preserve the connections the learner drew, including a mistaken one. They may be about to test it.

Let a paragraph, an actual slide, a drawing, a simulation, a writing area or an editor occupy the same space as the lesson evolves. Within the current lesson, either participant can refer to an earlier finding, diagram or passage and return to the problem they left. The tutor can hold a scene for a prediction, change an existing object or annotate a source. [Listening and handover](teaching.md#thinking-aloud) govern when it may intervene.

**Keep the experiment responsive.** Sketching, changing viewpoint and replaying a trial should respond immediately, even while the tutor prepares something new. If the learner asks for a change that takes time, keep the current scene usable. A late reply must never overwrite a newer experiment or interrupt a gesture.

While the learner works, the tutor can prepare a demonstration, test or hint in the background. Reconsider the preparation as the learner changes their idea. If they solve the problem, drop the hint. Never give the learner busywork to cover a delay. [Productive struggle](teaching.md#productive-struggle) determines which work belongs to the learner.

Give both participants expressive tools for creating and changing the scene. Flawlezz handles layout, legibility, motion, timing and sound. Keep the surface quietly alive and preserve spatial continuity when it changes. Respect reduced motion and muted audio. Essential information remains available in words.

At a meaningful change of direction, the tutor keeps the current drawing and changes a copy. For example, leave a working route beside the one with a failed cable. Learners can also duplicate an experiment whenever they want. Keep every drawing editable, with its own undo history. Pull back from the actual drawing to compare the work, and move back into the drawing the learner chooses.

At the end, give the learner a [moment of accomplishment](teaching.md#closing-a-lesson) in the work itself. The map and further practice remain available on demand.

### Independent experimentation

The learner can change the setup, run a test, inspect the result and try again on their own initiative, including experiments the tutor never suggested. They can do this while thinking aloud without handing the conversation back. The tutor can invite a prediction and leave the learner in control of when to run the experiment.

Keep the learner's idea available for comparison with the result. For example, let them sketch the path of a ball dropped inside a moving train, release the ball and compare both paths from the platform. Changing the train's speed gives them another experiment without waiting for a tutor reply.

### A shared collection that keeps improving

Everyone benefits from the same collection of carefully illustrated objects, behaviors and layouts. Make them expressive enough that the tutor can compose most activities from existing parts.

**The tutor can improvise during a lesson.** When a learner wants to try something the collection cannot do yet, give the tutor broad freedom to invent a new interaction or behavior on the spot. Keep the learner's work intact and let them change or undo the addition. An idea can be useful for just this one experiment.

Build the collection gradually. Background agents anticipate common teaching needs, create missing parts and periodically review what already exists. Prefer extending a good part, combining overlapping versions and retiring redundant ones. Keep variations that matter for teaching. For example, adding lip rounding to one interactive mouth would let learners compare several vowel sounds across languages.

**Background agents can invent new ways to experiment.** For example, an agent could create a circuit simulator that lets learners wire up components and measure what happens. A tutor could use it to demonstrate a principle, leave a fault for someone to diagnose or give them an empty workbench. The learner can build a circuit the agent never anticipated and connect a meter to a graph. The tutor decides when to offer help.

When an improvisation has wider value, a background agent can later generalize, polish and test it for everyone. The lesson can continue independently of that review. A learner's recording, drawing, materials and lesson history stay separate. Everyone can use the collection regardless of whether they contribute. Improvements must preserve work in progress and the meaning of an experiment someone [brings back](#bringing-back-a-past-environment).

### Bringing back a past environment

From Home, the learner can ask “Can we go back to that network where I unplugged the wrong cable?” The tutor finds the setup from that description and brings it back if available. The learner needs no saved title, date or manual search. If two setups fit, ask briefly what distinguishes them.

Only look up or reuse a previous lesson's environment when the learner asks for it. “Let's practise routing again” names a topic and leaves the tutor free to choose a [fresh situation](teaching.md#practising-transfer). “Let's use that same network again” requests a particular setup. Resuming an unfinished lesson still restores the work in progress.

## Still open

Which environments are worth retaining, and how much state should be kept to restore them faithfully?

How should a longer explanation unfold within Scene? How should the tutor respond when the learner wants to test something outside the current simulation's assumptions? How should a rough sketch become interactive when its meaning is ambiguous? What happens when the learner is dragging a device while the tutor updates that diagram? How do we revisit a previous state without losing today's edits? The exact controls and way to compose a personalized ending are open.

The [original product brief](https://github.com/gabber235/Flawlezz/blob/v0.3.1/docs/product.md) describes the retired Mac and phone app.
