<h1 align="center">Flawlezz</h1>

<p align="center"><b>A tutor that teaches you the way a good teacher would.</b><br>
Say what you want to learn and why. Your tutor adapts each short lesson to how you think and remembers what you've learned.</p>

> **In development.** This is the new Flawlezz: one Flutter app for phones and computers, on a hosted backend. Its [releases](https://github.com/gabber235/Flawlezz/releases) use a development backend. The first app, for the Mac and iPhone, is still available as [v0.3.1](https://github.com/gabber235/Flawlezz/releases/tag/v0.3.1).

## Install

### Mac

You’ll need macOS 14 or newer. To speak with your tutor, you’ll need macOS 15 or newer.

1. [Download Flawlezz for Mac](https://github.com/gabber235/Flawlezz/releases/latest/download/Flawlezz.dmg) and open the file.
2. Drag Flawlezz onto **Applications**.
3. Open Flawlezz from **Applications**. If you open it from the download window, it can’t update itself.

The first time you open Flawlezz, macOS will block it because Flawlezz isn’t registered with Apple. Click **Done**, then open **System Settings > Privacy & Security**. Scroll down to **Open Anyway**, click it and confirm. You only need to do this once.

### Windows

You’ll need 64-bit Windows.

1. [Download Flawlezz for Windows](https://github.com/gabber235/Flawlezz/releases/latest/download/Flawlezz-win-Setup.exe) and run the file.
2. If you see “Windows protected your PC”, click **More info**, then **Run anyway**.

You don’t need an administrator account. Once installed, Flawlezz appears in the Start menu.

### Linux

You’ll need 64-bit Linux, glibc 2.35 or newer, GTK 3, libsecret and an unlocked keyring.

1. [Download Flawlezz for Linux](https://github.com/gabber235/Flawlezz/releases/latest/download/Flawlezz.AppImage).
2. Keep the file in a folder you can write to, such as `~/Applications`.
3. Open the file’s properties, allow it to run as a program, then open it.

### Updates

Flawlezz checks GitHub for updates and downloads them in the background. When an update is ready, you’ll see a small note on Home. It won’t interrupt a lesson.

Choose **Restart Flawlezz** to use the new version now, or keep going. The new version will open next time either way. Anything you haven’t sent will still be there.

Only on Mac, the first time you open Flawlezz after each update, macOS asks for your password so Flawlezz can read your saved sign-in from the Keychain. The message says that Flawlezz wants to access a key in your keychain and is expected because Flawlezz isn’t registered with Apple. Enter the password you use to log in to your Mac and click **Allow**. If you say no, you can try again in Flawlezz.

If you use a package manager, choose one of the other archives on the [release page](https://github.com/gabber235/Flawlezz/releases/latest). Those versions don’t update themselves.

## What works today

- **A tutor to come home to.** Choose what to work on or ask for a recommendation. Tell it you only have five minutes and the plan changes.
- **Your own materials.** Drop several pictures and documents into a message and the tutor works out what to read. You can also start a lesson from your Library.
- **Interactive questions.** Every question is open. Reason it through in your own words, draw it or work out a number. Try the offline lesson on the sign-in screen.
- **Lessons by voice or typing.** Think aloud for as long as you like; silence never sends anything. The tutor finds out what you already know with real questions, then helps you work out the rest yourself ([why it teaches this way](docs/teaching.md)).
- **Pick up where you left off.** A lesson reopens where you left it, even after a restart.
- **Memory.** It tracks how well each idea has stuck and brings it back when it is due.
- **The model you choose.** Bring your own key for Anthropic, OpenAI, Google or OpenRouter, or use an invite.

Voice on iPhone and Android, a hosted browser version, tutor-generated illustrations, more document formats and the map are still in development.

## Design and development

Start with the [product decisions](docs/product.md) and [how the tutor teaches](docs/teaching.md) for the intended experience. The [engineering roadmap](docs/rewrite/README.md) separates working code from prototypes and open questions. See [verification results](docs/rewrite/status.md) for dated checks.

## Run it

See the [app](app/README.md) and the [backend](backend/README.md). [CONTRIBUTING.md](CONTRIBUTING.md) explains how a change is proven.
