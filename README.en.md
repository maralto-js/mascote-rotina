# mascote_rotina

[English](README.en.md) · [Português](README.md)

Personal Android routine app: tasks, reminders, a PDF/comic library with a daily reading goal and Capi, a capybara mascot drawn 100% in vector with Flutter.

Everything runs on the device: no account, no cloud and no paid service. PDFs come in through the system picker (including Google Drive via SAF).

## Demo

[![Six real app screens: tasks, focus mode, reading, review, end of day and Capi](docs/demo/mascote-01.jpg)](docs/demo/mascote-demo.mp4)

15-second video with six real app screens using sample data. [Open the video](docs/demo/mascote-demo.mp4) · [Portfolio case with player](https://maraltostudios.pages.dev/en/work/mascote/) · [Public repository](https://github.com/maralto-js/mascote-rotina)

## Status

Current release: **`1.6.1+23`**. The project evolved through 23 versioned builds:

- `0.1.0`–`0.3.0`: tasks, light/dark theme, live Capi, PDF library and reader with daily goal, projects and weekly review.
- `0.4.0`: focus mode — blocks apps until the day's goal, with a 5-minute pass and session history.
- `0.5.0`–`0.8.0`: database export/import with validation, local notifications, accessibility (4.5:1 contrast, 48 dp targets, TalkBack labels, 200% font) and performance (cold open ~1.1 s, UI thread under 4 ms).
- `1.0.0`–`1.4.0`: release APK per ABI (~30 MB), pinned daily summary, editor above the keyboard, Capi moods and reactions, visual coherence across the four tabs.
- `1.5.0`: triage shortcuts `1`–`4`, `allowBackup=false`, release builds fail without a keystore, privacy policy.
- `1.6.0`: heads-up 1 h 30 min before a task, delete with confirmation and Undo.
- **`1.6.1`**: real recurrence — completing a daily, weekly or monthly task creates the next occurrence.

Screenshots from all phases are in [`screenshots/`](screenshots). Every released version is also committed under [`apk/`](apk) with its SHA-256 in the index.

## Stack

- Flutter 3.50.1 / Dart 3.14.0 (`package:material_ui/material_ui.dart`)
- Drift (SQLite) with streams straight into `StreamBuilder`, no external state management
- pdfrx 3.2.0 for the reader
- file_picker 13.4.1 (SAF), crypto 3.0.8 (SHA-256), path 1.9.1
- Focus mode: native Kotlin service (`FocusBlockerService`, foreground `specialUse`), `UsageStatsManager` + `LockOverlayActivity`, bridge `mascote/focus`
- Backup: `VACUUM INTO` in Dart + `BackupBridge` (SAF, validation and database swap) on the Settings tab
- Notifications: `flutter_local_notifications` 23 + `timezone`, inexact scheduling (`inexactAllowWhileIdle`, no `SCHEDULE_EXACT_ALARM`); everything is rescheduled on each app open
- Capi: vector `CustomPainter` with 5 moods drawn in code, one `CapiController` (`ChangeNotifier`) for the whole app and blink/ear/sleep timers; no new dependency

## Running

```bash
export JAVA_HOME="$HOME/dev/jdk17"
export PATH="$HOME/dev/bin:$HOME/dev/flutter/bin:$JAVA_HOME/bin:$PATH"

flutter pub get
flutter analyze
flutter test
flutter run
```

Release build (requires `android/key.properties` with the local keystore, which is not committed):

```bash
flutter build apk --release --split-per-abi
```

One APK per ABI lands in `build/app/outputs/flutter-apk/`; the `arm64-v8a` (~30 MB) is the one in [`apk/`](apk). The R8 `mapping.txt` stays beside the keystore, outside git.

## Structure

```
lib/
  app.dart, app_shell.dart        Tabs: Tasks / Projects / Library / Focus
  core/db/                        Drift: schema, DAOs, migrations
  core/storage/                   native channel (screen on, storage)
  core/theme/                     colour tokens, typography, spacing
  core/ui/                        shared editorial header and paper glow
  features/tasks/                 tasks, day card, editor
  features/plan/                  projects, inbox, review, home
  features/library/               shelf, import, detail, reader, page map
  features/mascot/                vector Capi and animation rig
android/app/src/main/kotlin/      `mascote/storage` channel and keep-screen-on
design/                           source art for the icon (Capi at 1024 px)
tool/                             icon build scripts
docs/plano/                       full plan, phase by phase, and decisions
test/                             DAO, notification, Capi, shortcut and recurrence tests (74)
```

## Decisions worth remembering

- Books and comics enter **only as PDF**; no CBZ/CBR and no metadata API.
- A page counts after **3 s visible**, measured by wall clock and also closed on page change, pause and exit. Fast paging does not count.
- `page_reads` is the source for the goal and the page map; `books.maxPage` is only progress position.
- Removing the file keeps cover, map and history; re-importing the same PDF (SHA-256) reconnects instead of duplicating.
- The reader is always dark and forces light system bar icons.
- Everything captured goes to the **inbox**; organising is the job of the weekly review, not of impulse.
- **Project = outcome + next action.** Without a next action, the card warns in amber.
- **Delete task** has two paths: the trash button in the editor (with confirmation and Undo) and swipe left in the list. Undo restores title, notes, date, recurrence, project and completion.
- **Recurring tasks**: completing the occurrence keeps it in history and creates the next one — daily adds 1 day, weekly respects marked weekdays (without them, +7) and monthly keeps the day, falling back to the last day of a shorter month. Overdue tasks jump to the first date after now. Completing again does not duplicate.
- The weekly review is frozen when closed: deleting tasks later does not change history.
- The **daily summary** lives in a pinned silent notification (id 9000) and updates about 1 s after any database write; tapping it opens Tasks and the **Anotar** action opens capture.
- **Capi reacts** to real events: completing a task, creating a task, hitting the reading goal and 4 min idle (sleep). Long press is affection; tap or returning to the app wakes it. A switch in Settings disables reactions without stopping breathing; `disableAnimations` keeps a static pose.

The full plan, with costs, risks and acceptance tests, is in [`docs/plano/`](docs/plano).

## Privacy and distribution

- What stays on the device, every permission and why, backup and deletion: [`docs/PRIVACIDADE.md`](docs/PRIVACIDADE.md).
- Android developer verification registration: [`docs/plano/Registro-Developer-Android.md`](docs/plano/Registro-Developer-Android.md).
- Since `1.5.0`, Android automatic backup is disabled (`allowBackup="false"`): the database does not go to Google Drive and moving devices uses the backup exported from Settings.
