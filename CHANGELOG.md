# Changelog

Notable changes to Daylist, newest first. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-22

The first release.

### Added

- A menu bar list for each day, with a week strip to move between days.
- A menu bar icon that shows a tick when today is clear, a list when tasks are left, and an orange star when any of them is important.
- Editing a task in place by clicking its text.
- Starring important tasks, which stay above the rest.
- Dragging tasks to reorder them within the starred or unstarred group.
- Adding a link by clicking a task's link icon and then copying a link in any app.
- Moving a task to another day, deleting it and undoing changes.
- Settings for which days have a list, moving unfinished tasks to today, hiding finished tasks, showing a task count in the menu bar and opening at login.
- Tasks saved only on this Mac, with no network requests.

### Not yet tested

- Attaching a link copied from a real web browser. The feature was tested with a simulated clipboard.
- The menu bar icon's right-click menu, and closing the list by clicking outside it.
- Opening at login.
- The interface on anything other than macOS 27 on Apple silicon. The pipeline only checks that the app starts on macOS 26.

[Unreleased]: https://github.com/JacobFitzp/daylist/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/JacobFitzp/daylist/releases/tag/v0.1.0
