# Workspace code

How the Workspace runs the learner's code, and the tutor's, in nearly any language.

## Goal

The owner: "Instead of supporting individual languages, it would be much more useful to support virtually all of them. Can you figure out if that is possible and, if so, how we can do this effectively?"

## Decided

| Decision                   | In the owner's words, and why                                                                                                                                                                                                                          |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| A Linux VM on the Mac      | "as with many other features in the application, I think we do the Linux VM on the Mac. Make it as small as possible and as reusable as possible." Picked over WebAssembly, a Linux inside the web view and hosted sandboxes.                          |
| Every desktop              | "we have to think about how this also works on Linux, and how this works on Windows. Because this is not just for me; it is also for other people."                                                                                                    |
| Hidden when not possible   | "if it's not possible to do something, or if somebody doesn't have it configured, then, of course, it doesn't show up as an option."                                                                                                                   |
| libkrun as the VM layer    | One small `flawlezz-sandbox` program on libkrun (macOS 14+ and Linux KVM with the same API), WSL 2 on Windows, hidden when unavailable.                                                                                                                |
| Downloaded, not bundled    | "build it into the app, though not on mobile; as an external download since many people likely won't need this." Turned on in Settings, each file checked against a sha256 built into the engine.                                                      |
| The tutor reads along      | "Reads along: the tutor sees every run quietly, and replies when the learner presses Check." Picked over reacting to every run and over seeing only Check.                                                                                             |
| The tutor runs code itself | "can the agent use it itself? if it needs something for physics, write and execute code on its own: simulations, much more difficult math." Shown as "Small card: a chip like 'Worked it out in Python' that opens to the code and output."            |
| A real settings page       | "in general, we need a much more formalized settings page, because there are now a ton of settings." The hosted options live there. Polished after the owner's notes on Done versus X, turning Code off, and saying how the sandbox keeps things safe. |
| Several AI accounts        | "Several at once: connect many providers; pick any model from any of them."                                                                                                                                                                            |

## How it works

- `sandbox/`: `flawlezz-sandbox` with probe, pull and run (a request on stdin, the outcome on stdout). Images are pulled by digest and unpacked once. Each run boots its own libkrun VM with the image shared read only, a throwaway tmpfs layer mounted inside the VM, the learner's files in `/work` as an unprivileged user, hard memory, CPU and time limits, and the network off unless asked.
- `engine/src/code-runner.ts` probes once and queues runs; `engine/src/code-setup.ts` owns the download (off, downloading, ready, unavailable).
- The screen's Workspace is CodeMirror with highlighting by file name, the tutor's check files read only, Run and Check.
- Measured: python:3.13-slim ran in 0.98 s in total, 83 ms of it inside the VM; warm runs are about 0.4 s end to end.

## Dropped

| Try                                                          | Why it was dropped                                                                                                                         |
| ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------ |
| WebAssembly in the web view (Pyodide, ruby.wasm, Runno)      | About 5 to 7 languages, not "virtually all"; Pyodide alone takes 4 to 5 s to start.                                                        |
| A whole Linux in the web view (CheerpX, container2wasm, v86) | CheerpX needs a paid license, container2wasm is experimental and slow, v86 is 32 bit only.                                                 |
| Hosted sandboxes (e2b, Daytona, Modal, Judge0, Piston)       | Code leaves the device and costs money per hour; kept as a later option in Settings.                                                       |
| Apple Containerization                                       | Measured well (0.5 s boot, 47 ms warm exec) but macOS 26 only, Swift only and slower to boot; libkrun covers more desktops with one piece. |
| Copying the image root per run                               | 1.4 s for Python and 7 s for gcc per run; replaced by the throwaway layer inside the VM (77 ms).                                           |

## Open

- Hosting the runner download: the manifest has no release URL until a release pipeline exists.
- Progress while a first language downloads.
- Windows through WSL 2, and a check on Linux with KVM.
