# Product plan

## Positioning

**Hold the EXIF**: keep the photo,
leave its hidden data behind.

- Audience: photographers and
  privacy-aware people who recognize
  EXIF or want to inspect the details.
  Explain fields without a glossary.
- Working subtitle: View & Remove
  Metadata. EXIF is the hook, not the
  limit of what we may support.
- No ads, account, backend, analytics,
  or cloud upload. “Import” means pick
  a file to process on the device.
- Not a photo editor. Do not imply
  the app hides clues in the pixels,
  renames files, or makes sharing
  anonymous.

## Status

1.0.0 (build 18) has been on the App Store
since 2026-12-28:
https://apps.apple.com/us/app/hold-the-exif/id6849408248

It has everything first planned: JPEG, HEIC,
PNG and WebP photos, MOV and MP4 videos,
batches and the Share menu entry. What is
left is under "Open" below.

1.1.0 adds Korean (see "Languages") and
drops the 20-file limit (see "Decisions so
far"). Not uploaded yet.

## How it must behave

Rules for every format and entry point, new
ones included:

- Show what the input holds: a short summary
  and a technical details view.
- Write a separate copy. Never edit, delete
  or replace the input.
- Preserve visible orientation and
  appearance. Do not silently resize, change
  format, or replace a Live Photo with a
  still. If an export re-encodes the image,
  disclose it.
- Reopen the copy and inspect it. Report what
  was removed, kept or could not be verified,
  and tell "not present" from "removed". No
  success claim on an unsupported or
  unverifiable export.
- Clean up temporary files without breaking
  the receiving app's read.
- Add a format only once its export meets the
  same tests, and list what's supported.

## What earns trust

- Compare the exact bytes supplied and
  exported, not just a list of tags the
  export API said it removed. An
  importer may supply a representation
  rather than the library original.
- For each format, test GPS, timestamps,
  camera info, EXIF thumbnails, and
  private XMP/IPTC data. Use an
  independent fixture check so one
  parser’s blind spots don’t pass.
- Distinguish private data from
  render-critical information such as
  orientation and color profiles.
  Keep needed info or preserve its
  effect without making a blanket
  “all metadata removed” claim.
- Cover a clean input, a tagged input,
  a corrupt input, canceled import,
  export failure, and an unchanged
  original. Include a rotated photo
  and a nondefault color profile.
- Before releasing a new format or
  entry point, try it on a real iPhone:
  import, save and share, then reopen
  that copy. Record what was actually
  verified.

## Decisions so far

Kept here so the next session needn't find
them in old pull requests. Shipped in 0.9.7
(#31) unless noted.

- **Try Again.** When a copy can't be saved
  or read back ("Couldn't make a copy", or
  "Not enough storage" since 1.1.0), the
  problem screen offers
  Try Again above Choose Another File. It
  keeps the photo or video and makes the copy
  once more. Problems opening a file
  (damaged, unsupported, too big) keep the
  single button, as trying again can't help,
  and a failure inside a batch stays a row in
  the list. No automatic retry: the user
  decides.
- **Indigo.** One tint for the whole app:
  buttons, links, row icons, Start Over and
  progress bars. The system blue beside
  indigo buttons looked unintended. A verdict
  keeps its own colors: green when a copy
  passed, orange when not.
- **No limit on how many; storage decides.**
  Decided 2027-01-02, in 1.1.0, replacing "20
  at once" (0.9.7): the maintainer wanted no
  count limit, with a check that there is
  room instead. A batch takes any number of
  photos and videos. Before a file is
  written, the app checks it fits in the
  free storage iOS reports, leaving 100 MB
  (`Storage`): a clean copy before it is
  saved, and a video before it is kept to
  work on, which must fit twice, as its
  clean copy is as big. What doesn't fit
  answers "Not enough storage". A single
  file's copy then offers Try Again. A
  batch stops there: copies already made
  stay, and the rest are listed "Not enough
  storage" without being read. The size of
  a Photos pick isn't known until it loads,
  so the check is per file, never a total
  up front.
  - Memory: a batch's photo copies are kept
    without their preview drawing (up to
    about 4 MB each), which is drawn again
    from the copy's file when its row is
    opened (`Copy.light`, `Copy.preview`).
  - The Share menu: iOS needs a number in
    the activation rule, so it offers the
    app for up to 1,000 photos and up to
    1,000 videos. Beyond that iOS doesn't
    list the app.
  - Say "any number" or "many", never a
    figure, and never "unlimited" without
    the storage condition.

## Languages

English and, from 1.1.0, Korean (a best
effort by Claude, to be checked by a native
speaker). iOS picks the app's language from
the phone's preferred languages: an iPhone
set to Korean shows the app and its Share
menu screen in Korean with nothing to set
up, and Settings > Hold the EXIF > Language
picks another for this app alone. Sizes,
dates and numbers follow the phone's region.

What stays as it is:

- The app's name, "Hold the EXIF", and
  format names (EXIF, XMP, IPTC, JFIF, HEIC,
  Live Photo).
- What a photo holds (camera names, comments,
  dates as stored): shown as found.
- A clean copy's file name: `Photo 1.jpg` or
  `Video 1.mov` in every language, as
  `Exports` writes it. The Korean text
  quotes those names in English; the list of
  copies says "사진 1".
- The App Store listing, its screenshots and
  the support and privacy pages: English
  only.

Wording chosen: a clean copy is "깨끗한
사본", a video "비디오" and a Live Photo's
still "스틸 사진" (as iOS says them), the
picture data "이미지", and sentences end
formally ("-습니다").

Before each release, look over the
translated screens:

1. CI draws them itself (the template's
   `Translated screens` step of `Build &
   Test`, from the release that has it): in
   a PR that changes the String Catalog,
   and in any run of the `iOS` workflow
   started by hand, e.g. on the release
   commit. It draws every screen in each
   language the catalog has besides English
   and uploads them as the run's `screens`
   artifact, a folder per language. Nothing
   in this repo is needed for it.
2. Claude downloads the artifact and looks
   at every image for text cut off,
   overlapping or wrapped inside a word,
   English left on screen, and a translation
   that reads oddly where it stands.
3. Fix what's off in a PR (wording in
   `HoldTheEXIF/Localizable.xcstrings`,
   layout in the view) and run it again.

Every PR's CI already checks that each
string has every language, with matching
placeholders. Another language needs only
its words in the catalog.

## Checked on an iPhone

By the maintainer, with 1.0.0 build 18 on
2026-12-26:

- HEIC photos from Photos and from Files:
  cleaned, saved, shared and reopened, in the
  app and elsewhere.
- Photos and videos shared together, 20 or
  fewer in all. More than 20 in all answered
  "Too many at once". With 21 or more of one
  kind iOS doesn't offer the app. That is
  expected: the activation rule allows 20 of
  each.
- Cancel during a batch of 7 videos (a single
  8-minute video cleaned too fast to cancel).
- The indigo tint and the green verdict in
  dark mode.

Try Again after a failed copy was skipped on
purpose, as it needs a nearly full phone;
CI's tests cover it. Don't ask again.

## Open

- [ ] On a phone: a large batch (100 or
  more), picked in the app and shared from
  Photos, never tried. The Share extension
  gets much less memory than the app; CI
  covers 25 at once, not the extension's
  limit.
- [ ] "Not enough storage" needs a nearly
  full phone, like Try Again above; CI's
  tests cover it with made-up free space.
- [ ] With 1.1.0: the listing's "up to 20"
  line, the third screenshot's caption and
  the App Review notes (`docs/APPSTORE.md`,
  "To change with 1.1.0").
- [ ] On a phone: JPEG, PNG and WebP photos,
  and a single video, never tried there.
- [ ] On a phone: light mode, and the orange
  verdict in either mode, never looked at
  (the maintainer always uses dark mode).
- [ ] With the next version: correct answer 3
  in the App Review notes
  (`docs/APPSTORE.md`, "App Review").
- [ ] iPhone Duo screenshots: drawn, to be
  uploaded with a version before April 2027
  (`docs/APPSTORE.md`, "Pictures").
- [ ] Korean, before 1.1.0 is uploaded: look
  over every picture in a run's `screens`
  artifact ("Languages"), light, dark and
  large. Seen so far (Dec 31, a trial run
  before the step was released): all 33
  screens in large text, with nothing cut
  off or left in English by mistake. At
  that size a few lines break inside a
  Korean word; left as it is.
- [ ] Korean: a native speaker's read of the
  wording.
