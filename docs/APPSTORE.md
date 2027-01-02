# App Store listing

The text and pictures for the App Store, and
how to add them from an iPhone. This is what
1.0.0 went live with. The maintainer edits
it in App Store Connect and may change it
there, so update this file to match. Keep
every claim true to the app (AGENTS.md,
"Claims about the app").

The app's page:
https://apps.apple.com/us/app/hold-the-exif/id6849408248

The next version's page, once one is added
(the maintainer's sign-in):
https://appstoreconnect.apple.com/apps/6849408248/distribution/ios/version/inflight

## Pictures

- Screenshots: an agent runs
  `.github/appstore-zip.sh` and sends the
  zip. On the version page, under "App
  Previews and Screenshots", the "1 Medium
  (required)" folder goes in "iPhone with
  Dynamic Island (medium display)". The "2
  Large" folder goes in the large display's
  section, in "View All Sizes in Media
  Manager", and the "3 iPhone Duo" folder in
  "iPhone Duo" there. Upload one picture at
  a time, 1 to 5: picked together, they
  land in the order they finish. Pictures
  save as they upload; there's nothing to
  tap.
- Header (optional):
  `docs/appstore/header.png`, on the "Header
  and Search Results" Header tab. No search
  results image: search then shows the first
  three screenshots.
- iPhone Duo screenshots (2007 x 2853, the
  inner screen open, `-duo`) are drawn since
  the template's v2.20.0 and not uploaded
  yet. They are optional until April 2027,
  then required for apps built with the iOS
  27.1 SDK or later. Their safe area is an
  iPhone's, as Apple publishes none, and no
  Dynamic Island is drawn; nothing has been
  seen on a real Duo.

## Text

Name (30 characters at most):

```
Hold the EXIF
```

Subtitle (30; the header picture shows it,
so redraw the header if it changes):

```
View & Remove Metadata
```

Promotional text (170; can change any time
without a new version):

```
See what a photo or video gives away: location, date, camera and more. Make a clean copy, check what's gone, then share it. Your original is never changed.
```

Description:

```
Photos and videos carry more than the picture: where and when they were taken, which camera and lens, sometimes names and serial numbers. Hold the EXIF shows you what's inside, makes a copy without it, and checks the copy before you share it.

• See what a file contains: location, capture date, camera and lens, names and serial numbers, editing software, embedded thumbnails, XMP and IPTC metadata, comments and data hidden after the image
• Make a clean copy. Your original is never changed
• Every copy is read back and checked: the app shows what was removed and what was kept, and only offers a copy that passes
• JPEG, HEIC, PNG and WebP photos, without re-encoding the picture
• MOV and MP4 videos up to 4 GB: the metadata is blanked out in place, and the picture and sound aren't re-encoded
• Clean up to 20 photos and videos at once
• Works from the Share menu in Photos, Files and other apps
• Share or save the clean copy from the Share menu

A Live Photo's clean copy is a still photo, and the app says so. Photos can be up to 50 MB and 100 megapixels.

No account, no ads, no tracking. Files are inspected and cleaned on your iPhone, and the app never uploads them. A clean copy goes wherever you choose to share or save it. The app removes data stored in the file; it doesn't change what the picture itself shows.
```

Keywords (100, commas, no spaces after
them; the name's and subtitle's words are
searched already):

```
gps,location,photo,privacy,strip,geotag,scrub,clean,iptc,xmp,heic,video,camera,eraser,jpeg,share
```

## Other fields

- Category: Photo & Video (Utilities as the
  second).
- Support URL:
  https://gastly92.github.io/hold-the-exif/
- Privacy policy URL:
  https://gastly92.github.io/hold-the-exif/privacy.html
- Copyright: `2026` and your name.
- Age rating: answer "None" or "No" to
  every question (4+).
- App Privacy: "Data Not Collected" (see
  `site/privacy.html`).
- Price: Free, in all 175 countries and
  regions.
- Leave Marketing URL, App Clip, iMessage
  App and Game Center empty.
- Build: tap "Add Build" and pick the new
  version's.
- App Review Information: untick "Sign-in
  required" (the app has no accounts), add
  your contact details (only Apple sees
  them), and paste the notes below.
- Release: "Automatically release this
  version" goes live once Apple approves;
  "Manually release this version" lets you
  choose the day.

The category, age rating, price, App Privacy
and the privacy policy URL are under
Distribution at the top, not on the version
page. "Add for Review" comes last.

Learned doing 1.0.0 from an iPhone
(2026-12-26):

- App Store Connect works in Safari on the
  phone as it is; don't suggest "Request
  Desktop Website". The App Store Connect
  app can't upload pictures.
- Version: a new version page said `1.0`.
  Set it to the app's version exactly
  (`MARKETING_VERSION`, here `1.0.0`) before
  adding the build.
- The subtitle isn't on the version page: it
  is on App Information, with the category,
  Content Rights ("No, this app does not
  contain, show, or access third-party
  content") and the age rating.
- App Privacy: after answering, tap Publish,
  or the answers stay a draft.
- Export compliance, if asked: the app uses
  no encryption of its own
  (`ITSAppUsesNonExemptEncryption` is NO).
- Chosen for 1.0.0: "Automatically release
  this version".
- For an update, also expect "What's New in
  This Version", and remove the last
  version's screenshots from every size
  before adding new ones (One Hundo's
  notes).

What's New in 1.1.0 (a draft; the listing
itself stays in English):

```
Clean as many photos and videos at once as your iPhone has room for: the limit of 20 is gone. The app checks there's storage for each copy before it starts.

Hold the EXIF now speaks Korean: on an iPhone set to Korean, the app and its Share menu screen show in Korean with nothing to set up.
```

### To change with 1.1.0

1.1.0 drops the limit of 20 files at once
(`docs/PRODUCT.md`, "Decisions so far"). The
text above is what's live; when 1.1.0 is
submitted, change it in App Store Connect
and here:

- Description: replace "Clean up to 20
  photos and videos at once" with:

  ```
  • Clean many photos and videos at once
  ```

- Screenshots: upload the new set. The
  third one's caption now reads "Clean many
  at once".
- App Review notes, answer 3: replace
  "Picking several files (up to 20) cleans
  them together." with:

  ```
  Picking several files cleans them together.
  ```

- App Privacy stays "Data Not Collected":
  the app reads how much storage is free to
  check a copy fits, and keeps or sends
  nothing. The privacy manifest declares
  that read (disk space, reason `E174.1`).

Notes for App Review:

```
No account or sign-in. Tap "Choose from Photos" or "Choose from Files" and pick a photo or video; the app lists the metadata it finds. Tap the button at the bottom to make a clean copy: the app writes a separate copy without that metadata, reads it back and shows what was removed and kept. "Share or Save" then opens the system share sheet. The same flow is in the Share menu of Photos and Files ("Hold the EXIF"). Everything runs on the device; the app has no server and collects no data.
```

## App Review

Apple answered the first submission of 1.0.0
with "Information Needed" (Guideline 2.1), as
it did One Hundo's 1.0. It wanted a screen
recording on a physical iPhone, from launch
through the typical flow, and the answers
below. They were sent on 2026-12-27 and the
app went live on 2026-12-28. They are also in
the App Review notes field, under the notes
above, so keep them true as the app changes.

```
1. A screen recording made on a physical iPhone is attached. It starts with launching the app and shows the typical flow: choosing a photo, viewing its metadata, making a clean copy, the check of that copy, and sharing or saving it. The app has no accounts, registration or sign-in. It has no user-generated content and users can't interact with each other. The app is free, with no paid content or features.
2. Hold the EXIF shows the metadata stored inside a photo or video (location, capture date, camera and lens, names, serial numbers, editing software, embedded thumbnails and more) and makes a separate copy without it. Photos and videos carry this data without showing it, so people can give away where they live or when they were somewhere just by sending a picture. The app solves this by showing what a file contains, writing a clean copy, then reading that copy back and listing what was removed and what was kept before the user shares it. The original is never changed. The target audience is anyone who shares photos or videos and wants to control what goes with them: people selling items online, parents, journalists, and privacy-conscious users in general.
3. No sign-in or credentials are needed, and no sample files: any photo or video on the device works (a photo taken with the iPhone's Camera with location on shows the most). Launch the app, tap "Choose from Photos" or "Choose from Files" and pick a photo or video. The app lists the metadata it finds. Tap "Make Clean Copy" at the bottom; the app writes the copy, checks it and shows what was removed and kept. Tap "Share or Save" to open the system share sheet. Picking several files (up to 20) cleans them together. The same flow is also available from the Share menu in Photos and Files, as "Hold the EXIF".
4. The app doesn't use or depend on any external services, tools or platforms. Files are inspected and cleaned on the device with the app's own code; it has no server, analytics, authentication, payments or AI services, and never uploads files.
5. The app functions the same in all regions.
6. The app doesn't operate in a highly regulated industry and doesn't include protected third-party material.
7. The app has no In-App Purchases.
```

To correct when the notes are next edited:
answer 3's "any photo or video on the device
works" says more than the app does. Say "a
supported photo or video (for example a
photo taken with the iPhone's Camera, or a
MOV or MP4 video up to 4 GB)". What it
supports is in the description above.
