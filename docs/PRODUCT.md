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
