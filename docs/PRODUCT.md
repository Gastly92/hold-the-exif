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

- [ ] On a phone: JPEG, PNG and WebP photos,
  and a single video, never tried there.
- [ ] On a phone: light mode, and the orange
  verdict in either mode, never looked at
  (the maintainer always uses dark mode).
- [ ] With the next version: correct answer 3
  in the App Review notes
  (`docs/APPSTORE.md`, "App Review").
- [ ] iPhone Duo screenshots, before April
  2027 (`docs/APPSTORE.md`, "Pictures").
