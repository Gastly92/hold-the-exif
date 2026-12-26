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

## First usable version

The plan the app was built from, kept as
written. All of it is implemented and merged
as of 0.9.7, with the steps it calls next or
later: HEIC, PNG and WebP, the Share Sheet
entry, batches and video. Implemented is not
verified on a phone: see "Still to verify" at
the end.

1. Pick one photo from Photos or Files.
   Show the supplied file type and any
   import limits. Start with JPEG. Add
   HEIC only once its export meets the
   same tests; list supported formats.
2. Show what is present in the input:
   location, capture date, camera and
   lens, and other recognized fields.
   Use a short summary and a technical
   details view.
3. Create a separate output. Never
   edit, delete, or replace the input.
   Preserve visible orientation and
   appearance; do not silently resize,
   change format, or replace a Live
   Photo with a still. If an export
   re-encodes the image, disclose it.
4. Reopen the output and inspect it.
   Report what was removed, retained,
   or could not be verified. Distinguish
   “not present” from “removed.” No
   success claim on unsupported or
   unverifiable exports.
5. Share or save the resulting copy.
   Clean up temporary files without
   breaking the receiving app’s read.

Start with the main app to prove the
pipeline. An iOS Share Sheet entry
point is next, so the user can select
Hold the EXIF without launching the
app first. Batch mode, video, and
other file formats follow separately.
Do not silently treat a video or a
Live Photo as a supported still.

## What earns trust

- Compare the exact bytes supplied and
  exported, not just a list of tags the
  export API said it removed. An
  importer may supply a representation
  rather than the library original.
- For JPEG, test GPS, timestamps,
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
- Before beta, use a real iPhone to
  import from Photos and Files, save
  and share, then reopen that copy.
  Record which formats and fields
  were actually verified.

## Decisions so far

Kept here so the next session needn't find
them in old pull requests. Shipped in 0.9.7
(#31) unless noted.

- **Try Again.** When a copy can't be saved
  or read back ("Couldn't make a copy", e.g.
  storage full), the problem screen offers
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
- **20 at once, combined.** A batch is at
  most 20 files, photos and videos counted
  together, whether picked in Photos or Files
  or shared from another app. The Share menu
  offers the app for up to 20 photos and up
  to 20 videos (iOS counts each kind on its
  own), so a share of more than 20 in all
  still opens, and the app answers "Too many
  at once". Say "up to 20 photos and videos
  at once", never 20 of each.

## Still to verify

No item below has been reported checked on
a real iPhone. 0.9.7 was tested in CI's
simulator and snapshots only and never
uploaded to TestFlight. 1.0.0 is the same
code with the version raised; its build 18
is on TestFlight, and the maintainer found
it fine for release on 2026-12-26 (see
"Releasing 1.0.0"), with no item named.
Tick a box when someone has done it on a
phone, with the build, the date and what was
seen.

- [ ] Import from Photos and from Files,
  clean, save and share; then reopen that
  cleaned copy in the app and elsewhere and
  confirm what is gone and kept. Note which
  formats and fields were actually checked.
- [ ] Share Sheet with mixed input: several
  photos and videos shared together from
  Photos or Files, 20 or fewer in all, and
  more than 20 ("Too many at once").
- [ ] Try Again after a failed copy (e.g.
  storage full): the photo or video is kept
  and the copy is made once space is free.
- [ ] A large video: tap Cancel while its
  copy is being made, and confirm the app
  starts over, usable, with no copy offered.
- [ ] The indigo tint and the verdict colors,
  in light and dark.

## Releasing 1.0.0

The maintainer asked for the 1.0.0 release on
2026-12-26. A fix found on the phone ships as
a later build of 1.0.0, or as 1.0.1: App
Store Connect takes no version below 1.0.0
once it is uploaded.

The version page in App Store Connect (the
maintainer's sign-in):
https://appstoreconnect.apple.com/apps/6849408248/distribution/ios/version/inflight

- [x] Merge the version bump to `main`
  (#35, 2026-12-26).
- [x] Run the TestFlight workflow on `main`
  and read "Upload succeeded" in its log:
  1.0.0 build 18, tagged `v1.0.0-build18`
  (2026-12-26).
- [ ] Go through "Still to verify" on that
  build. On 2026-12-26 the maintainer tried
  build 18 on a phone and said the app looks
  fine for the 1.0.0 release, without saying
  which items below were tried, so their
  boxes stay open.
- [ ] Upload the screenshots by hand in App
  Store Connect (no workflow does it). An
  agent runs `.github/appstore-zip.sh` and
  sends its zip. On the version page, "View
  All Sizes in Media Manager": the "1 Medium
  (required)" folder (1206 x 2622) goes in
  "iPhone with Dynamic Island (medium
  display)", the "2 Large" folder
  (1320 x 2868) in the large display's, one
  picture at a time, 1 to 5. There are no
  iPhone Duo shots (2007 x 2853) yet: One
  Hundo's notes say Apple requires them
  from April 2027.
- [ ] Optional: the product page header,
  `docs/appstore/header.png`, drawn by
  `.github/app-header.sh`, on the version
  page's "Header and Search Results" Header
  tab. Its subtitle is the working one,
  "View & Remove Metadata": redraw it if the
  listing's differs.
- [ ] Pick the build on the 1.0.0 version
  page and submit it for review.
