# AGENTS.md

Shared instructions for every agent in
this repo; `CLAUDE.md` imports them for
Claude. Notes that name Claude Code's
tools mean: use your own equivalent.

For any pull request work, follow
[REVIEWING.md](REVIEWING.md):
@REVIEWING.md
When authoring a pull request, follow
[WORKFLOW.md](WORKFLOW.md):
@WORKFLOW.md
For local time and notifications, follow
[PREFERENCES.md](PREFERENCES.md):
@PREFERENCES.md
For decisions and session handoffs, follow
[CONTINUITY.md](CONTINUITY.md):
@CONTINUITY.md
All four are identical copies of the
masters in `Gastly92/agent-city`. Change
them there first, then copy every master
to every repo.

HoldTheEXIF: a SwiftUI iPhone app, set up
for developing entirely from an iPhone
with Claude Code and the GitHub app,
never a desktop or Mac. Everything that
needs a Mac (building, testing, signing,
uploading) runs in CI.

## This app
- What it is: **Hold the EXIF**, a native
  iPhone utility to inspect what's
  embedded in a photo, remove private
  data from a copy, and verify what's
  gone before sharing. No ads, accounts,
  backend, analytics or uploads; the
  original is never changed.
- On the App Store since 2026-12-28
  (1.0.0); 1.1.0 adds Korean. What is
  still open is in
  [the product plan][plan], "Open". Read
  that plan before writing app code, and
  [the listing][listing] before changing
  what the App Store says.
- Display name **Hold the EXIF**;
  internal target and scheme
  `HoldTheEXIF`.
- Bundle ID `com.gastly92.holdtheexif`
  (Apple ID 6849408248).
- Decided behavior, with the reasons in the
  product plan ("Decisions so far"): Try
  Again after a failed copy
  (`Stage.failed`, `Session.retry()`), but
  not for problems opening a file or inside
  a batch; one indigo tint (`ScreenHost`'s
  `.tint`), never the system blue; at most
  20 files at once, photos and videos
  counted together (`Opening.batchLimit`).
- Parsing and cleaning are in
  `Models/` (`JPEGFile` segments,
  `HEIFFile` items and boxes, `PNGFile`
  and `WebPFile` chunks, `TIFF`/
  `Exif` fields, `Inspection` kinds,
  `Cleaner`, `Report`), the flow
  in `Support/Session.swift` (pick,
  inspect, clean, save, read back,
  compare). `SamplePhoto` builds the
  synthetic photos tests and screens use
  (`SampleHEIC` the HEIC ones, from a
  48 × 32 libheif file; `SamplePNG`
  the PNGs, drawn in code; the tests'
  `WebPMaker` the WebPs, from a 48 × 32
  libwebp file).
  Videos (MOV/MP4) are read in parts
  (`ByteSource`, `FileBytes`), never
  whole: `VideoFile` boxes,
  `VideoTags`, `VideoMedia` (tracks,
  samples, fingerprint) and
  `VideoCleaner` (same-size patches on
  a copy of the file; nothing moves).
  `SampleVideo` builds the made-up MOV.
  The Share extension
  (`HoldTheEXIFShare/`, "Hold the EXIF"
  in other apps' Share menus) compiles
  the app's code and shows the same
  flow (`ScreenHost(session:done:)`)
  with a Done button; `SharedPhoto`
  reads what's shared. Only its entry is
  untested (`.github/untested.txt`).
  For SwiftData, notifications, settings or
  a long-press helper, start from the
  template's sample.
- Only the maintainer merges. Do not
  register Apple identifiers, publish,
  or start TestFlight unless the
  maintainer asks. Never request keys or
  secrets in chat.
- Use synthetic media in tests. Do not
  commit user photos or their metadata.
- Do all inspection and export
  on-device. Do not send media,
  filenames or metadata to logs,
  telemetry or servers.
- Keep parsing and export logic in
  `Models/` or `Support/`, apart from
  views, and test it with synthetic
  fixtures.

[plan]: docs/PRODUCT.md
[listing]: docs/APPSTORE.md

## Pull requests
- Each agent uses its own default branch
  prefix (Claude: `claude/`, Codex:
  `codex/`) and targets `main`. Push only
  to your own branch.
- CI can commit snapshots to a PR branch,
  so fetch the branch head before pushing.

## Building
- This container is Linux: nothing
  Swift/Xcode builds locally. CI is the
  compiler.
- CI is shared. `ios-build.yml` and
  `record-snapshots.yml` call the template's
  `app-ci.yml`, `testflight.yml` its
  `app-upload.yml`, `pages.yml` its
  `app-pages.yml` and `snapshot-status.yml`
  its `app-status.yml`, all pinned to one
  release of `Gastly92/ios-template`, and run
  its scripts at that release from `.ci`. The
  pin is whatever `ios-build.yml` says
  (`app-ci.yml@v...`): read it there, as a
  version written in a doc goes stale. A CI
  or script fix is made in the template and
  reaches here as a Dependabot PR moving
  every pin to the new release: check its CI
  and the release notes; the maintainer
  merges.
- How that CI works is the template's to
  explain, at the release pinned, not this
  file's: the jobs and test sessions, what a
  docs-only PR or push skips, when a run
  reuses an earlier one, which stalls get a
  second try, how images are recorded and
  what holds a merge. Read its `AGENTS.md`
  ("Building") and `docs/` at that release,
  `docs/CI-REUSE.md` above all. After running
  `.github/setup-ci.sh`:

  ```sh
  git -C .ci show HEAD:AGENTS.md
  git -C .ci show HEAD:docs/CI-REUSE.md
  ```

  or open the tag on GitHub. The setup
  guides are there too, not in this repo:
  `docs/NEW-APP.md`, `SNAPSHOT-APP.md`,
  `IOS-UPDATES.md`, `ICLOUD.md`, `SCHEMA.md`
  and `WIDGETS.md`, also where a shared
  script names one. A
  green check alone doesn't say a build was
  tested: read the run's summary, and report
  reuse as WORKFLOW.md says.
- This app's settings, the same in
  `ios-build.yml` and `record-snapshots.yml`:
  `ui-tests: FlowTests` and
  `compiled-strings: true`; `parallel` is
  off, so one Mac runs every session.
  `translations.yml` runs the shared
  scripts from `.ci` (the template's
  `actions/ci`), pinned with the rest.
  `CI Gate` (`gate.sh`, a job of
  `ios-build.yml` itself) is the single
  pass/fail check for a PR and needs only the
  shared jobs (`Checks`); a job added there
  goes in the gate's `needs`. The `main`
  ruleset requires it and `Snapshots`, so
  keep both names.
- Tests: `HoldTheEXIFTests/` (unit tests
  for logic in `HoldTheEXIF/Models/`) and
  `HoldTheEXIFUITests/` (XCTest UI tests
  that launch the app and check the
  screen).
  Both run in the scheme's test action.
- Screens: every full screen is a view in
  `HoldTheEXIF/Views/Screens/` (one per
  file; pieces of screens go in
  `Views/Components/`). Each screen and
  screen state has a case in `ScreenID`
  (`HoldTheEXIF/Support/`, also compiled
  into the UI tests) and is shown by
  `HoldTheEXIF/Views/ScreenHost.swift`,
  which UI tests open directly with
  `-showScreen <id>`. CI's `Screen list`
  check fails if a screen in
  `Views/Screens/` isn't in `ScreenHost`.
  `Build & Test`'s `Screen list gate`
  (`unpictured.sh`) fails on view code no
  ScreenID draws (from the localization
  shard's coverage), so every state gets a
  snapshot. Lines that are never drawn
  (what a tap does, a sheet's contents) go
  in `.github/unpictured.txt` with why.
- Accessibility: use system colors and
  text styles (or `@ScaledMetric` for big
  custom sizes) so text scales and both
  light and dark mode work; the
  `fixed_font_size` lint rule flags fixed
  sizes. Large text snapshots show every
  screen scaled. Check on the phone too
  before a release.
- All user-facing text must be
  translated (English and Korean; see
  Languages in `docs/PRODUCT.md`):
  - In views, pass literals to `Text`,
    `Label`, `Button`, etc. Helper
    parameters that reach `Text` are
    `LocalizedStringKey`, not `String`.
    Never join text with `+` (one literal,
    or a `"""` literal with `\` line
    breaks).
  - Text built in `Models/` or `Support/`
    uses `String(localized:)`, as whole
    sentences (no gluing words together).
    A SwiftLint rule flags plain sentences
    there.
  - Words that change with a number ("1
    day" / "2 days") get plural forms in
    `HoldTheEXIF/Localizable.xcstrings`;
    edit its JSON by hand (no Xcode
    here). Korean has only `other`.
  - Every string goes in that catalog
    with its Korean (`ko`) translation,
    in the same PR. A translation may
    reorder placeholders (`%2$lld …
    %1$lld`). Best effort is fine;
    native speakers check later. The
    app's name stays "Hold the EXIF"
    (`shouldTranslate` is false).
  - CI's `String catalog` check
    (`check-strings.py`) fails on catalog
    keys no Swift string uses any more
    (delete them with the code), and on
    keys missing a translation into any
    language the catalog has, or with
    placeholders that don't match. With
    the
    `compiled-strings` setting, the build
    also fails on a string the compiler
    found that the catalog lacks
    (`compiled-strings.py`), and if the
    app lacks a language's folder. A new
    language needs only its translations:
    these checks and the release screens
    pick it up from the catalog.
  - `LocalizationTests` runs every
    `ScreenID` in a pseudo-language that
    brackets translatable text, and fails
    on unbracketed text
    (`LocalizationCheck`; tell it which
    system text to let through).
  - Before a release, the `Translated
    screens` workflow
    (`translations.yml`) draws every
    screen in each translation (light
    and large text; `Looks.check` saves
    them) for Claude to look over; see
    Languages in `docs/PRODUCT.md`. Not
    part of every PR's CI, so languages
    don't add to its time. It is this
    repo's own Mac job, so `xcode-27` is
    listed in `.github/actionlint.yaml`
    and its `runs-on` follows the
    template's runner image.
- SwiftLint runs in CI with `--strict`
  (warnings fail). Config:
  `.swiftlint.yml`. Every opt-in rule is
  on; the few turned off each say why
  there. When two rules disagree, keep the
  one that makes code shorter. No
  `swiftlint:disable` comments in code:
  fix the cause (a flagged line usually
  has a cleaner form), or turn the rule
  off in `.swiftlint.yml` with a reason.
  Run `.github/scripts/swiftlint.sh`
  before pushing Swift changes: CI's
  `SwiftLint` check runs the same script, in
  Docker with the version the template
  pins (the session start hook prepares
  it).
- Lines max 45 chars, so a diff line fits
  a phone in portrait without wrapping.
  This covers docs, YAML and scripts too:
  CI's `Line length` check runs
  `check-lines.py` (it skips URLs, single
  unbreakable words, Markdown tables and
  code blocks, and `uses:` lines). It
  reads only files git tracks, so `git
  add` new files before running it.
  Indent with 2 spaces. To fit:
  - Prefer short, clear names; a long line
    often means a name could be shorter.
  - Pull deeply nested view code into a
    small helper view or property, but
    only where nesting is what pushes lines
    over.
  - Use the helpers: `.testID(_:)`,
    `.fullWidth(_:)`, `.wrapsText()`
    (`Views/Components/ViewHelpers.swift`);
    in UI tests `App.show`, `App.start`,
    `app.text/button/bar(_:)`,
    `element.appears()`.
  - Long text uses a `"""` literal with
    `\` line breaks (one key, still one
    sentence).
  - Otherwise wrap: one argument per line
    is fine.
- Wrapped Swift lines go in one level (2
  spaces), never aligned by hand:
  SwiftLint's `indentation_width` rule
  checks it.
- Compiler warnings are errors, and every
  target builds in Swift 6 language mode,
  so data races are compile errors. The
  `unchecked_concurrency` lint rule bans
  the ways around that check
  (`@unchecked Sendable`,
  `nonisolated(unsafe)`,
  `@preconcurrency`). A handler for
  notifications Apple posts from
  background threads (Core Data,
  CloudKit) is `@Sendable` and hops to
  the main actor itself (`Task {
  @MainActor in … }`): a main-actor
  handler compiles but crashes when the
  post comes from another thread.
- Coverage gate (`coverage.sh`): every line
  of the app must run in tests (unit,
  snapshot and UI tests all count); the
  log names each untested function. Keep
  decisions out of views: put them in
  `Models/` or `Support/` and unit test
  them. Pass in outside pieces (store,
  clock, notifications) so tests can fake
  them. For an Apple class tests can't
  fake (e.g. `CKContainer`), declare a
  protocol with only the methods used,
  conform the class in an empty extension
  (`extension CKContainer: Cloud {}`), and
  pass fakes in tests. An Apple object
  tests can't make (e.g. a CloudKit
  event): read its fields by key-value
  coding, so a test can post an
  `NSObject` with the same `@objc`
  properties. Every button and branch in
  a view needs a UI test or snapshot that
  reaches it; code nothing can reach gets
  deleted. A view using Swift's automatic
  initializer shows its private property
  defaults as untested; give it an
  explicit `init`.
- UI tests launch the app with `App.start`,
  which passes `-uiTesting`; the app then
  turns off UIKit animations, so a tap never
  lands on a screen still sliding in. No
  retries or longer waits in UI tests. When
  CI runs a test session once more is the
  template's rule, at the release pinned
  (`launch-stall.py` and its `AGENTS.md`):
  only on a detected stall sign, never blind,
  with a warning and a summary line. Any
  other failure stands, a failed screen jump
  included. App Store posters are drawn with
  Core Graphics (`Poster`, in the `Screens`
  package), with no retry: SwiftUI's
  `ImageRenderer` now and then stalled on the
  GPU-less runners and drew them all black.
- Don't end a UI test, or a step of
  one, with `app.terminate()`: the next
  `App.start` closes the app anyway, and
  an explicit terminate now and then hung
  on CI for a minute, then failed the
  run ("Failed to terminate", pid 0).
  The terminate inside `App.start` can
  hang the same way; `run-tests.sh` then
  runs the shard once more.
- What slows CI (measured in an app made
  from this template, gastly92/novarena
  PR #33): on the 3-core runners the iOS
  simulator keeps the load at 300-600 for
  the whole test run (widgets,
  wallpapers, accounts, Health,
  shortcuts), so each app launch takes
  10-15 s. Moving that work around
  (building in each shard, booting during
  the build), pausing iOS services, or
  caching a booted simulator didn't help.
  Launching less did, so UI tests show
  screens within one launch: with
  `-screenJumps`, the app's `JumpHost`
  (`screenJumps`) shows a hidden toggle
  opening a button for each screen, which
  removes the last screen's copies
  (`AppLaunch.reset`, as a launch does)
  and builds the screen afresh, with a
  new session saving its copies in a
  folder of its own (`AppLaunch.store`:
  the session left may still be clearing
  its copies). A test opens a screen
  with `App.show(screen)`: the first
  launches, the rest jump within that
  app, launching again (logged) only if
  a jump fails. `LocalizationCheck`
  checks every screen in one launch the
  same way and fails a screen whose jump
  fails. A test of the jump itself uses
  `app.jump(to:)`, which fails instead of
  launching the app (`JumpTests`). A test
  that leaves something over the app
  (the Files picker) launches with
  `App.start`. When a screen depends on
  something new (a setting, a file),
  reset it in `AppLaunch.reset` too.
- The jumps (`screenJumps`, for the app),
  `ScreenJumping` and
  `LocalizationCheck` (for UI tests) and
  `Poster` (for unit tests) are
  the template's `Screens` package,
  which `project.yml` lists from `.ci`
  (the template's `.github` at the
  release this repo pins), so a release
  bump brings its fixes; never edit it
  in `.ci`. The app keeps what's its
  own: `ScreenID` (`Sendable`, and
  `Jumpable` in `AppLaunch.swift`, which
  the Share extension doesn't compile),
  what a jump resets and the check's
  allow-list.
- In `@MainActor` tests, wait with
  `await fulfillment(of:)`, never
  `wait(for:)`: it blocks the main actor,
  so work that needs it never runs. Keep
  a `ModelContainer` alive as long as any
  context from it: a context whose
  container was freed crashes.
- Read many elements in one accessibility
  snapshot (`app.snapshot()`), not
  element by element: hundreds of separate
  queries a screen timed out when a runner
  stalled.
- Snapshot tests take a picture of every
  `ScreenID` with `Looks.check` in light,
  dark and large text (on a screen three
  phones tall, so long screens show in
  full), on a fixed day (`\.now`; views
  read "today" from it, not `Date()`).
  Images live in
  `HoldTheEXIFTests/__Snapshots__/`.
  How images are recorded and compared is the
  template's, at the release pinned (its
  `AGENTS.md`, "Building", with
  `docs/SNAPSHOT-APP.md` and
  `docs/IOS-UPDATES.md`): missing images, the
  `record-snapshots` label, the `Snapshots`
  hold, the iOS saved in
  `__Snapshots__/iOS.txt` and the precision.
  What to do here: CI commits missing images
  to the PR branch, so fetch before pushing
  again, and look at them in that commit, as
  a new image was only compared with itself.
  After an intended visual change, add the
  `record-snapshots` label first, then push,
  and don't delete images in that push; the
  label comes off after one recording, so a
  later visual change needs it again. A
  failed comparison uploads `snapshot-diffs`.
  A run GitHub holds behind "Approve and run"
  is the owner's to approve: inspect it,
  never approve it yourself. Re-record after
  Xcode, iOS or snapshot library updates.
  Nothing animated on a snapshot screen (a
  `ProgressView` spinner draws a different
  frame each run): use a still image. Don't
  loosen `precision: 0.9999`: at 0.99 a
  changed date format passed.
  Tests run in US English and UTC whatever
  the simulator's settings (`project.yml`
  scheme, `App.start`).
- Test-only Swift packages are declared in
  `Packages/TestSupport/Package.swift`
  (pinned with `exact:`), which tests
  `import TestSupport` to get. Dependabot
  opens weekly PRs for them, and daily
  ones for the GitHub Actions and the
  template's release:
  check CI and summarize what changed
  (release notes); the user merges. If
  snapshots change, re-record them before
  merging.
- CI's `actionlint` and `ShellCheck` checks
  (steps of the template's `Quick checks`
  job) run actionlint on `.github/workflows/`
  and ShellCheck on every `*.sh`. The session
  start hook installs both, at the versions
  the template pins, so run them before
  pushing workflow or script changes. Without
  that hook, run `bash .github/setup-ci.sh`
  and add `~/.cache/app-venv/bin` to `PATH`.
- `.github/scripts` is not this repo's: it is
  an ignored link into `.ci` (the template's
  `.github` at the release pinned), which
  `.github/setup-ci.sh` makes and
  `.gitignore` lists. Git tracks nothing in
  it, so a file added or edited there never
  reaches a commit or CI; locally it may
  linger and skew later checks, or be lost
  when `.ci` is made again, so put nothing
  there. This app's own scripts live in
  tracked paths outside it
  (`.github/app-scene.py`, which draws the
  App Store shots' photo), and workflows and
  docs name them there. A fix to a shared
  script is made in `Gastly92/ios-template`
  and arrives with a release.
- Periphery (CI step after the build)
  fails on unused code. Delete it rather
  than ignore it; no `periphery:ignore`
  comments. For a real false positive,
  restructure the code or ask the user.
- The app saves nothing between
  launches. Clean copies go in a
  temporary folder (`Exports`, behind
  `CopyStore` so tests can fake it),
  cleared on the next copy, Start Over
  and launch. Each video picked or
  shared is kept apart in another
  (`Videos`); the session deletes all
  but the one it shows (and any that
  comes too late, or a batch's once
  copied), and all on Start Over and
  launch. Each `ScreenID`
  builds its `Session` from `SamplePhoto`
  (`ScreenState.swift`). What a photo
  holds is shown with `value.` test IDs,
  which `LocalizationTests` lets through.
- The Xcode project is generated from
  `project.yml` by XcodeGen. Never add a
  `.xcodeproj`; put new source files
  under `HoldTheEXIF/` (picked up
  automatically) and
  build settings in `project.yml`.
  Info.plist is generated from
  `INFOPLIST_KEY_*` settings there. Add
  permission strings the same way.
- After pushing, check CI with the GitHub
  MCP tools (`actions_list`,
  `get_job_logs`) and fix failures before
  calling the work done. Re-read Swift
  changes carefully first, since each CI
  round trip takes a few minutes.

## Shipping to the phone (TestFlight)
- `.github/workflows/testflight.yml`
  (manual, `workflow_dispatch`) archives,
  cloud-signs with an App Store Connect
  API key, uploads to TestFlight, and tags
  the commit (e.g. `v0.4.6-build12`).
- The one-time setup is done (App Store
  Connect app, API key, and the repo
  secrets `APPLE_TEAM_ID`,
  `ASC_ISSUER_ID`, `ASC_KEY_ID` and
  `ASC_KEY_P8`). To replace a key, see the
  template's `docs/NEW-APP.md`. Never
  print, log, or ask for the secrets.
- Walking the user through any setup (a
  new key, iCloud, a widget): in the
  chat, one step at a time, waiting for
  each, never only in a PR description.
  Ask for a one-time setting before the
  step that would trip over it. Give each
  page's direct link; ask the user to
  copy a value only in the step that
  pastes it; put every name or value to
  copy in its own code block (a table
  cell can't be copied alone).
- When asked to ship or test on the
  phone, trigger it with
  `actions_run_trigger` (`run_workflow`,
  `workflow_id: testflight.yml`,
  `ref: main`). Verify the log shows
  "Upload succeeded". The build shows in
  TestFlight about 5–15 min later.
- Version scheme (`MARKETING_VERSION` in
  `project.yml`; Apple allows only three
  numbers): patch for bug fixes, minor for
  new features, bumped in the same PR.
  1.0.0 is released, so the next upload
  needs a higher version (1.0.1 or 1.1.0):
  App Store Connect takes no more builds of
  a released one. Build number =
  workflow run number (automatic).
- iOS 17+, iPhone only, portrait.
  `ITSAppUsesNonExemptEncryption` is NO;
  keep it that way unless adding real
  encryption.
- Capabilities that need entitlements
  (HealthKit, push, iCloud, App Groups)
  need extra signing setup: a
  `.entitlements` file via `project.yml`,
  the capability enabled on the App ID,
  and the file named in `testflight.yml`
  (`entitlements:`): it archives with
  `CODE_SIGNING_ALLOWED=NO`, so the
  shared workflow signs them in and checks
  the signed app has each
  (`entitlements.sh`). Run it with
  `upload` off to check without
  uploading. iCloud sync
  step by step, with what was learned
  building it: the template's
  `docs/ICLOUD.md`. A Home
  Screen widget (an app extension: its
  own entitlements in `extensions:`, App
  Groups matching the app's, and the
  coverage policy for code tests can't
  run, `.github/untested.txt`): its
  `docs/WIDGETS.md`.
- Keep the privacy manifest
  (`HoldTheEXIF/PrivacyInfo.xcprivacy`) and
  the privacy page (`site/privacy.html`)
  true to what the app does: update both
  when adding tracking, collected data, or
  APIs Apple requires a reason for (e.g.
  `UserDefaults` / `@AppStorage`: reason
  `CA92.1`). `PrivacyInfoTests` checks the
  manifest.
- Claims about the app are accurate and
  scoped, wherever they appear: the App Store
  listing and its privacy answers, posters
  and captions, `site/`, the README and
  in-app copy. Say what the app itself does,
  not what happens to the user's data
  everywhere. Before writing "nothing leaves
  the phone", "offline", "no data collected"
  or the like, account for each way out: what
  the user shares or saves on purpose (the
  Share Sheet, Files, Photos), what the
  system syncs or backs up (iCloud, CloudKit,
  device backups, App Groups and the
  Keychain), and every outside service the
  app or its backend talks to (an API, a
  sign-in, a bank or AI provider). Name the
  exception or narrow the claim, and keep the
  listing, the privacy manifest and the
  privacy page saying the same thing. A claim
  no test or code path backs is rewritten or
  dropped. For this app: it uploads nothing
  and has no server, but a clean copy the
  user shares or saves goes wherever they
  send it, and the original keeps its data.
  Say "the app never uploads your files" or
  "cleaned on this device", not that a photo
  is private or anonymous once shared
  (`docs/PRODUCT.md`, "Positioning").
- `site/` holds the App Store support and
  privacy pages; `pages.yml` publishes
  them to GitHub Pages (calling
  `app-pages.yml`) on each push to
  `main` that changes them, at
  `https://<owner>.github.io/<repo>/` and
  `.../privacy.html` (the URLs App Store
  Connect asks for). Keep the support page
  true to the app's features.
- App Store screenshots: `AppStoreTests`
  draws them with `AppStoreShots` from the
  same screens as the snapshots, framed
  and captioned by `Poster` (the
  `Screens` package's `Posters` product,
  so a release bump brings its fixes; the
  app keeps its shots, captions and
  colors), at the sizes App Store
  Connect takes; the images to upload are
  in
  `HoldTheEXIFTests/__Snapshots__/AppStoreTests/`.
  Update the shots and captions when a
  pictured screen or a listed feature
  changes. The photo they show is
  `HoldTheEXIFTests/Scene.jpg`, a made-up
  scene drawn by
  `.github/app-scene.py` (run it
  to redraw), given the sample's metadata
  (`SamplePhoto.tagged(_:)`).
- Keep the neon serving tray artwork in
  AppIcon.appiconset. Default and dark
  use the same PNG. Tinted uses its
  grayscale equivalent. The template's
  app-icon.sh would overwrite them.
  The product page header
  (`docs/appstore/header.png`) is drawn from
  that artwork by `.github/app-header.sh`,
  not the template's `app-header.sh`.
  `.github/appstore-zip.sh` zips the
  screenshots for upload from the phone.
