<h1 align="center">Flawlezz</h1>

<p align="center"><b>An AI tutor that teaches like an experienced teacher.</b><br>
Give it your material. It finds out what you already know, teaches you in short lessons with pictures you can play with, and remembers what you know.</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/desktop/dark/the-tutor-answers-with-a-picture-the-learner-can-play-with.webp">
    <img alt="A learner asks why averages end up bell shaped; the tutor answers with a formula and a chart of dice averages, and the learner drags the number of dice from 1 to 10 until the bars form a bell" src="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/desktop/light/the-tutor-answers-with-a-picture-the-learner-can-play-with.webp" width="100%">
  </picture>
</p>

Flawlezz is an installed app for the Mac and the phone, not a website. You bring your own AI key. Your material, the map of what you know and your keys are kept on your Mac; only what a turn needs goes to the AI model you picked.

## How it teaches

### It starts from what you already know

Drop in your slides, a textbook chapter or a paper, or just say what is going on ("I have a statistics exam in three weeks"). While it reads, the tutor asks a few sharp questions, so no lesson is spent on what you already have.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/desktop/dark/showcase-probe.png">
  <img alt="The tutor reads the learner's notes and asks a question card; the learner's answer is marked spot on" src="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/desktop/light/showcase-probe.png" width="100%">
</picture>

### It teaches with pictures you can play with

Ideas come with interactive visuals beside the chat: step through them, drag a slider, see what changes. A writing pad for working things out by hand, a code workspace that runs your code, and voice for thinking out loud are there when a lesson needs them.

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/desktop/dark/showcase-hero.png">
    <img alt="On the Mac: the tutor's answer beside a chart of where the average of 10 dice lands" src="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/desktop/light/showcase-hero.png" width="75%">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/phone/dark/showcase-hero.png">
    <img alt="The same lesson on the phone" src="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/phone/light/showcase-hero.png" width="21.5%">
  </picture>
</p>

### It remembers what you know

Every idea you meet lands on a map of what you know, grouped into regions, and stays there from one lesson to the next. The tutor uses it to pick the next step and to tell you where you stand.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/desktop/dark/showcase-map.png">
  <img alt="The map of what a learner knows: descriptive statistics mostly known, estimation started, hypothesis testing still open" src="https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/desktop/light/showcase-map.png" width="100%">
</picture>

### In short lessons, not one endless chat

A lesson is about one idea and takes about half an hour, so there is always a good place to stop. When it ends, the map lights up what is yours now.

## Status

The first version works: the Mac app with the tutor, lessons, material, web search, voice, a code workspace and a writing pad, and a phone app that reaches the Mac. It has run on the Mac and in the iPhone simulator, not yet on a real phone. There is no release to download yet; you can build it from source (see [CONTRIBUTING.md](CONTRIBUTING.md)).

## How it is built

```mermaid
flowchart LR
  screen["screen<br/>React, Mac and phone"] -- "commands" --> engine
  engine -- "conversation stream" --> screen
  shell["shell<br/>Rust, Tauri 2"] -- "starts, speech" --> engine
  phone["phone app"] -- "iroh link" --> shell
  engine["engine<br/>TypeScript on Bun"] -- "tutor turns" --> models["AI models<br/>(pi-ai)"]
  engine -- "code runs" --> sandbox["sandbox<br/>libkrun micro VM"]
```

- **engine**: owns everything the app knows: the tutor, your material, the map of what you know, and your keys.
- **screen**: one interface for the Mac and the phone; it shows what the engine says and sends what you do.
- **shell**: the Mac app around them. It starts the engine, hears speech, and links your phone to your Mac.
- **sandbox**: runs the code you write in a lesson inside a small virtual machine of its own.

How the tutor teaches is written down in [docs/teaching.md](docs/teaching.md), and how its visuals work in [docs/visuals.md](docs/visuals.md).

## Every picture here is the real app

The pictures and the film above are not mockups. The app's own tests play a learner through the real screen against a scripted tutor and take them, and every push to `main` that passes its checks updates them through the [Fearlezz](https://github.com/fearlezz-dev/fearlezz) proof host. A change that alters one is reviewed before and after on its pull request.
