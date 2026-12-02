# Better Space

A ⌘Tab window switcher for macOS that jumps between Spaces **instantly**, with no slide animation.

Better Space is a personal fork of [BetterCmdTab](https://github.com/rokartur/BetterCmdTab) by [@rokartur](https://github.com/rokartur). It keeps everything BetterCmdTab does and adds the instant Space switching from [InstantSpaceSwitcher](https://github.com/jurplel/InstantSpaceSwitcher) by [@jurplel](https://github.com/jurplel), updated so it works on macOS 27.

## What's different from BetterCmdTab

- **Instant Space switching on macOS 27.** Pick a window that lives on another Space (or in full screen) and you land there right away. BetterCmdTab's original trick stopped working on macOS 27, so this fork uses the newer method ported from InstantSpaceSwitcher (`BetterCmdTab/System/ModernDockSwipe.swift`). It also works when the window is on another display.
- **Space number on screen.** After an instant switch, a small overlay briefly shows which Space you landed on. You can turn it off.
- **Never quits background apps.** The switcher refuses to quit menu bar and background apps (such as InstantSpaceSwitcher), so a stray ⌘Q in the switcher can't close them.
- **Its own app identity.** The app is called "Better Space" (bundle id `pro.betterspace.BetterSpace`) and keeps its settings in `~/.config/betterspace/`, so it can sit next to an official BetterCmdTab install without clashing.
- **One-command install** with a stable local signature, so macOS remembers the permissions after every update.

## Install

There is no download yet. You build it on your own Mac.

**You need:** a Mac with Apple Silicon or Intel, and Xcode 26 or newer (free from the App Store). Open Xcode once after installing it so it can finish setting up.

```bash
git clone https://github.com/nbngtn/better-space.git
cd better-space
./install.sh
```

The script builds the app, signs it, replaces `/Applications/Better Space.app`, and opens it. The first run creates a signing certificate called "Better Space Local" in your keychain, and macOS may ask for your password once to trust it.

### Permissions

On first launch, open **System Settings → Privacy & Security** and turn on Better Space under:

- **Accessibility**: required. Without it ⌘Tab does nothing.
- **Screen Recording**: needed for live window previews.

Then quit and reopen Better Space so the permissions take effect. Because every build is signed with the same certificate, you only have to do this once.

### Update

```bash
cd better-space
git pull
./install.sh
```

## Settings

The Space options are in **Settings → Contents** (or search "space" in Settings):

- **Switch Spaces without animation**: the instant switching described above.
- **Show Space number after switching**: the Space number overlay.

For instant switching, keep **System Settings → Desktop & Dock → "When switching to an application, switch to a Space with open windows for the application"** turned on.

Every other option (layouts, search, browser tabs, window tiling, filters, hotkeys, and more) works as in BetterCmdTab. See the [BetterCmdTab docs](https://bettercmdtab.app/docs).

## Works well with InstantSpaceSwitcher

Better Space handles ⌘Tab. For trackpad swipes and keyboard shortcuts between Spaces, run the original [InstantSpaceSwitcher](https://github.com/jurplel/InstantSpaceSwitcher) alongside it. The two don't conflict.

## Notes

- This fork is built for macOS 27. Other parts of the app still support macOS 13 and later, as upstream does.
- The in-app updater and "About" links still point to the upstream BetterCmdTab project. Update Better Space with `git pull` and `./install.sh` instead.
- Privacy is unchanged from upstream: no telemetry, analytics, or account.

## Credits and license

- [BetterCmdTab](https://github.com/rokartur/BetterCmdTab) by [@rokartur](https://github.com/rokartur), licensed under GPL v3. This fork is based on it.
- [InstantSpaceSwitcher](https://github.com/jurplel/InstantSpaceSwitcher) by [@jurplel](https://github.com/jurplel), MIT license, Copyright (c) 2026 jurplel. The macOS 27 Space-switching code is ported from it.

Better Space is released under the [GPL v3](LICENSE), the same license as BetterCmdTab.
