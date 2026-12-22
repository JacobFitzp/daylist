# Daylist

[![CI](https://github.com/JacobFitzp/daylist/actions/workflows/ci.yml/badge.svg)](https://github.com/JacobFitzp/daylist/actions/workflows/ci.yml)

A small todo app for the macOS menu bar, with one list per day. Needs macOS 14 or later.

## Install

Download `Daylist.zip` from [Releases](https://github.com/JacobFitzp/daylist/releases), unzip it and move Daylist to Applications.
The app isn't notarized by Apple, so macOS blocks it the first time. To allow it, open System Settings, Privacy & Security, and choose Open Anyway.

## Build and run

```bash
./scripts/build-app.sh
open build/Daylist.app
```

Move `build/Daylist.app` to `/Applications` before turning on "Open at login".

## Use

- The menu bar icon is a tick when today is clear and a list when tasks are left. An orange star means one of them is important.
- Type in **New Task** and press Return.
- Click a task's text to edit it. Return saves and Escape reverts.
- The star keeps a task at the top. Drag a task to reorder it among the starred or unstarred tasks.
- Click a task's link icon, then copy a link in any app. The list stays open and adds the link by itself. Escape stops waiting.
- Right-click a task to delete it or move it to another day.
- ⌘[ and ⌘] change day, ⌘T goes to today, ⌘N adds a task, ⌘Z undoes and ⌘, opens settings.

## Data

Tasks stay on this Mac, in `~/Library/Application Support/Daylist/tasks.json`. The app makes no network requests.
The clipboard is read only between clicking a link icon and getting a link, for at most three minutes.

## Code

`Sources/DaylistCore` holds the task rules and has tests (`swift test`, which needs full Xcode on a Mac).
`Sources/Daylist` is the AppKit and SwiftUI app.

## Tests and releases

Every push to `main` and every pull request runs the tests, builds the app and checks that it starts.
To publish a release, move the Unreleased notes in [CHANGELOG.md](CHANGELOG.md) under the new version, then push its tag:

```bash
git tag v0.1.0
git push origin v0.1.0
```

## License

[MIT](LICENSE)
