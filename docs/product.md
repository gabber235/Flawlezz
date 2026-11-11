# Product

## The idea

Give the tool some learning material and say "go teach me about this". It finds out what you already know with as few questions as possible, then teaches you in short, distinct lessons with interactive visuals, and remembers what you know as time passes.

Inspired by [learnharness.ai](https://learnharness.ai/). It keeps the probing, the planning of gaps and the memory of what you know. It avoids what hurt there: a rigid workflow, needing to know everything upfront, one massive chat, too many features.

## Who it is for

- **First learner:** the person building it, a teacher and self-directed adult. The first goal is understanding a networking research paper on Starlink.
- **Later:** other people, who install it themselves and bring their own AI key.
- **Any subject.** Mostly computer science for the first learner, but it must work for chemists, physicists, mathematicians, historians and anything else someone wants to learn.
- **Not public yet.** It gets vetted first. Paid licences or a public release may come later.

## Requirements

### The application

- A **real installed application**, never a website. Nothing has to be hosted.
- Runs on **Mac** and on a **phone or tablet**, and the phone gets connected.
- The laptop staying on is fine. Doing parts of the work away from the computer is very useful.
- Can be **given to other people**. Other platforms (Windows, Linux, Android) should stay possible.

### AI

- **Bring your own key.** OpenRouter with the Anthropic models comes first. A ChatGPT subscription and a direct Anthropic key must also be possible.
- Not tied to one provider. The landscape changes often.
- **One voice system** does dictation, note-taking and the scratch pad at the same time. It can run offline but does not have to. Sessions get very long, so cost matters when it runs online.

### Lessons

- **Distinct lessons**, not one massive chat, so there are easy breakpoints and you can stop at any moment.
- **Lesson length** of about 30 to 45 minutes felt perfect: large enough to feel good, not a drag.
- **No rigid loop.** A goal is loose: "here is some material, teach me".
- **Living plan:** gaps change while you learn and when you add material.
- **Felt progress:** see where you stand, what is open, what depends on what.
- **Memory that decays:** it remembers what you know and checks again as time passes.
- **Never assume timing.** Lessons may come back to back or days apart.
- **Sources:** local files, uploads, the web. Later, the browser tab you have open, for material that cannot be downloaded (for example a pharmacy course locked in a browser).

### Teaching and visuals

See [teaching.md](teaching.md) and [visuals.md](visuals.md).

### Interface, from the trial lessons

- Chat with **visuals to the side**. The tutor can show, hide and bring back a visual.
- **Hide the model's thinking**, because it gives away answers, but always show that it is busy.
- **Start map:** the units as a graph, where you stand, what this lesson is and why it comes first. It is a confidence boost.
- **End overview, extremely juicy:** what moved, what is now open, what is not tested yet and why. Maybe sound effects.
- **Earned skips** ("you've already done this") get juice too. They are a real motivator.
- **Prediction beside the visual,** so the scratch pad and dictation still work while answering. Dictation could fill it in.
- **Step captions** on visuals to reduce load.
- **Scratch pad:** while you talk through your reasoning, an AI listens and does the calculations. The point is knowing what to divide by what, not doing arithmetic. Later it can steer a visual while you talk. It only shows; it never speaks or interrupts.
- **Self reflection:** every so often the tool reviews all its logs and proposes changes to its own teaching rules. The learner approves them.

## Not wanted

- A fixed loop of puzzle, guess, gaps, lesson, explain back.
- A fixed sequence of screens to walk through.
- Multiple choice or yes or no questions in lessons (exam practice may use them when the real exam does), and asking how sure you are.
- Announcing the method ("quick check, about 6 questions").
- Lots of features.
- **Practising a skill** such as playing an instrument or speaking a language. Flawlezz teaches understanding, so music theory is in scope and piano practice is not.

## Direction so far

From the design discussion. Still being worked out.

- **The main screen is a chat, not a set of fixed pages.** The AI starts suggesting things based on what you have done, can draw things, shows the map when useful, and asks things like "which files do you want me to look at?". From there you can start a lesson and switch to it.
- **The main chat is fresh each time you open the app.** The tutor remembers you and suggests what to do.
- **A lesson is its own place** you switch to from the main chat. Stopping brings you back to a fresh chat.
- **The first chat is instructional.** A few lines and maybe buttons that make clear what you can do: say what you want, drop in a file or PDF, ask it to search the web. Enough options to start easily, not too many.
- **One overall space, not separate goals.** Drop in something new at any time and it becomes part of the whole. Subjects can be unrelated, as separate graphs.
- **The main chat gives quick help:** short answers and small visuals, then it offers a lesson. Real teaching and checking stay in lessons.
- **The connect page has the AI model and the voice system up front.** Web search and the phone sit under "more things". Web search: free open sources (such as Wikipedia and arXiv) always; for the whole web, the connected AI's search tool by default (about half a cent per search, shown quietly), or a keyless server, or search running on the Mac. Changeable later in settings.
- **The fresh chat sometimes shows what else is possible,** like "if you connect web search, I can do this", so features stay discoverable after setup.
- **On a normal day the fresh chat makes one clear suggestion,** with two small buttons for other things.
- **When a lesson finishes, the map takes over the whole window** and what you learned lights up. Still to work out: where "not tested yet and why" fits.
- **Stopping halfway saves what you earned.** Soon after, the tutor continues. If days have passed, it checks first, then continues or replans.
- **The map is one world of islands,** one per subject, with the current island centered and most visible but everything still in view. At the end of a lesson it starts zoomed in on what you finished, plays the juicy animation, then zooms out to show everything.
- **The tutor arranges the lesson.** When it is just talking, the chat fills the window. A visual slides in beside it when needed and leaves when done.
- **While you talk in a lesson:** live words when a model can do them (the last two or three lines, slowly scrolling), plus sums and notes that appear and hide by themselves. This needs more thought: it can be a superpower or useless.
- **What the voice system is for:** holding the numbers comes first. The tutor gets your raw transcript, never a summary. The visual reacting live to what you say is very useful. Notes on what you understood are a slippery slope.
- **The scratch pad holds whatever you are juggling:** sums, algebra steps, dates on a little timeline, lists of claims.
- **Sums are eager.** Say "27 times 3" and the result appears at once. It edits itself when you say more, sits just above your live words, and hides when no longer relevant.
- **The visual changing while you talk is wanted,** ideally included automatically by how visuals are built.
- **Predictions fill in as you talk,** in a box beside the visual, and update as you go. You lock it by saying "go" or tapping.
- **A wrong prediction stops where your reasoning split off,** and the tutor helps you find it. See [teaching.md](teaching.md).
- **A right prediction depends on the reasoning.** Good reasoning gets clear credit and can move on at once, with a bit more juice. You can always still watch it play.
- **A visual that leaves keeps a small card in the chat.** Tap it or say so to bring it back.
- **During a lesson the map is like any other visual.** The tutor slides it in when it means something, and you can ask for it.
- **A lesson opens with the map:** the whole world, then it zooms in to today and says why. Then teaching starts.
- **The phone does everything the Mac does.** The tutor knows it is a phone and arranges for it: stacks visuals, uses simpler ones, keeps steps short.
- **The phone pairs once by QR, even at home,** then reaches the Mac any way it can: home Wi-Fi, a private network the person already has, or a direct connection from anywhere. All should work, and ideally at no charge to whoever makes this.
- **When the Mac is off or asleep,** the phone says so and still shows your map and past lessons. The tutor waits until the Mac is back.
- **On the phone, the phone hears and the Mac thinks.** The phone turns speech into words, and only text goes to the Mac for the sums.
- **Reflection happens in the chat.** With real evidence, a fresh chat brings up one proposed change to the teaching, and you approve, change or refuse it by talking. You can also ask for it.
- **Only changes to how it teaches need approval.** Facts about you it just remembers, and you can see and undo them.
- **The look is bright and tactile:** bold colour and chunky buttons. Lexend for reading text, a chunkier rounded font for headings and buttons. Light and dark both, following the system setting.
- **Juice comes in three sizes:** big at the end of a lesson, medium for earned skips and good predictions, small and springy on every button and sum.
- **Sound is on, but never while you talk.** Sounds follow the three sizes and wait until you stop talking, or are skipped. One switch turns sound off.
- **Haptics on the phone scale with the three sizes:** a tiny tick for small moments, bigger for medium and big. If a phone cannot do a small enough tap, it skips it rather than make a small thing feel big.
- **When a lesson needs real work, the tutor brings the tool,** like a visual: a code editor that runs your test, or a writing pad for formulas and molecules (Pencil on iPad).
- **New material is read deeply while you talk.** It reads everything in the background while asking about you, then probes where your knowledge is as parts of the map are ready. The first lesson starts from your gap.
- **Buttons only for what matters.** Less important options are a line in the chat you answer by typing, and the tutor teaches them over time.
- **Different kinds of sessions for different kinds of learning.** A lesson is for understanding and the why. Remembering gets short refreshers, things woven into lessons, and flashcards for people who like them.
- **Each island's map has the shape that fits it:** a web of prerequisites, a timeline with linked people and causes, or another shape. The tutor picks.
- **Exams have a date and a format.** The tutor paces toward the date, says honestly what fits, and exam practice uses the real format.
- **The tutor composes freely.** A core principle: it gets many capable, easy tools and guidance on when to use which, then composes them for the learner and the moment, adapting through memory. For example, a question with no single right answer uses commit, then compare: you lock a position, then see how experts argued it.
- **No material still works.** With web search the tutor finds and shows sources. Without it, it teaches from what it knows, marked as not sourced, and offers to find or take material.
- **Short sessions fit the time.** With ten minutes the tutor picks something that ends cleanly: a refresher, one prediction, or one step of the next lesson.
- **Languages:** the tutor teaches in your language and quotes the source in its own language with a translation.
- **Honest about cost and privacy:** spend per lesson is quietly visible, and the connect page says plainly that material goes to the AI provider.
- **Images and audio** drop in like files. Video comes later.
- **Juice can be quiet.** A setting for full or quiet; progress always stays visible.
- **Meaning never lives only in a visual, sound or animation.** Full screen reader support, easier setup for non technical people, and learning together come later.
- **A few building blocks, composed by the tutor.** Scene (something that moves), Ask (commit, lock, reveal), Workspace (you make something), Source (a quote and where it came from) and Memory. The app owns each frame; the tutor fills it freely and combines blocks, guided by a playbook of recipes. When no block fits, the tutor builds its own card in a sandbox; escapes that keep coming back become new blocks. The playbook ships with the app; the tutor proposes new recipes in the chat for approval, like teaching rules.
- **No walls of text.** The tutor styles and colours its text (easy markdown), writes maths in LaTeX, and decides what is prominent and what sits in the background.
- **Probing is gentle.** It can use any lesson tool, including visuals, but never shows a gap as it finds one; gaps are tracked in the background. While reading, it shows what it is doing.
- **On the phone,** connect means pairing with the Mac, never picking a model. In a lesson the visual docks at the bottom and the chat moves up above it, still scrollable.
- **The phone link is proven on a real iPhone:** direct on home Wi-Fi and from cellular on most routers. When direct fails it falls back to the free relay and says plainly that the connection is slow, suggesting your own private network.
- **Voice sums work on a real voice:** in a small test, plain sums appeared about 0.3 s after the last spoken number and sums needing the model about 0.6 s, with no wrong sum left after a correction, for roughly $0.30 to $0.40 per hour of talking. Live timing inside the app is not tested yet.
- **No fixed journey** of "first do this, then go to this page".
- **Connecting comes first, in levels.** The AI model is needed. Other systems are optional, for example what the local scratch pad runs on. Optional features use what you set up, and some choices rule out others.

## Questions design must answer

Nothing below is settled unless "Direction so far" says so. Earlier builds made some of these choices silently; treat those as open. Start from the user journey, then the screens.

1. **First run:** how does someone install it, add an AI key and get to their first lesson?
2. **Adding a goal and material:** files, web pages, browser tab. What does that feel like?
3. **Home:** what do you see when you open it? Goals, lessons, progress, what to do next?
4. **Inside a lesson:** how do chat, visual, map, prediction and scratch pad share the screen on a Mac and on a phone?
5. **Stopping and coming back:** what happens mid-lesson, and how does the next lesson pick up?
6. **Start map and end overview:** how they look and animate, and where sound belongs.
7. **Mac and phone:** what can the phone do, and what still needs the Mac? How does pairing feel?
8. **Reflection:** how are proposed rule changes shown and approved?
9. **The look:** direction chosen (bright and tactile), font and details still open.
10. **Who else:** one or two goals unlike Starlink, to check it generalizes.
