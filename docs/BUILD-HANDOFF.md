# First build handoff

## 1. Import the iOS template

Open a new PR against this repo’s
`main` after the planning PR merges.
Do not create a second repository.

Follow “Into an existing repo” in
[the template’s new-app guide][guide].
The checked reference is `v2.4.2`.
Verify the current stable release
when you start and record the tag
and commit used. Import with
`git archive` from a separate clone.
Check collisions with README.md,
AGENTS.md, CLAUDE.md, REVIEWING.md, and
WORKFLOW.md before extracting. Keep the
project docs and fold app-specific
guidance back into the generated files.

Keep the upstream import and the app
rename in separate commits. Use:

```sh
.github/scripts/setup-app.sh HoldTheEXIF
```

- Display name: **Hold the EXIF**.
- Internal target: `HoldTheEXIF`.
- Proposed bundle ID:
  `com.gastly92.holdtheexif`.
  Verify before registering with Apple.
- Replace any sample branding and
  misleading sample privacy claims.
  Keep the product and handoff docs
  linked from the final README.
- Keep template CI, lint, localization,
  test coverage and snapshot checks.
  Run the template’s applicable local
  checks and report CI on the PR head.
- Follow the guide for snapshot app
  access and Pages. Set up protection
  for CI Gate and Snapshots only after
  the checks exist. Report which
  settings still need the maintainer.
- No signing, Apple credentials, or
  TestFlight upload in this setup PR.
  Do not weaken a gate to get green.

## 2. Build a narrow vertical slice

Open a follow-up PR for JPEG import,
inspection, export, and verification.
Keep parsing and export logic separate
from views and test with synthetic
fixtures. Replace the template sample
without losing the screen, snapshot,
accessibility, or localization tests.

Use [the product plan][product] for
behavior and release checks. Open
separate PRs for HEIC, the Share Sheet,
and later video support. Test imports
and outgoing copies on a physical
iPhone before calling them verified.

[guide]: https://github.com/Gastly92/ios-template/blob/v2.4.2/docs/NEW-APP.md#into-an-existing-repo-for-claude
[product]: PRODUCT.md
