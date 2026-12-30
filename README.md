# Hold the EXIF

Inspect what’s embedded in a photo.
Remove private data from a copy.
Verify what’s gone before sharing.

A native iPhone utility for people who
know what EXIF is or want to see exactly
what their files contain. No ads,
accounts, or uploads. Originals stay
untouched.

The name is a diner order: keep the
photo, hold the EXIF. The app is not a
retouching tool or a guarantee that the
image itself reveals nothing.

**[Get it on the App Store][store]** (free,
iOS 17 or later).

The app reads JPEG, HEIC, PNG and WebP photos
and MOV and MP4 videos, one at a time or up
to 20 together, from Photos, Files or another
app's Share menu. It shows what each file
holds and makes a separate copy with the
metadata it supports removed, keeping what
the picture needs to look the same
(orientation, color profile). It then reopens
that copy, reports what was removed and what
was kept, and offers only a copy that passed
the check.

Everything is done on the device, and the app
uploads nothing. A copy you save or share
goes wherever you send it; the original keeps
its data.

What the app is for and what has been decided
is in [the product plan][plan]. How it is
built, tested and reviewed is in
[AGENTS.md](AGENTS.md): CI comes from
[Gastly92/ios-template](https://github.com/Gastly92/ios-template),
at the release
`.github/workflows/ios-build.yml` pins. The
App Store text and pictures are in
[the listing][listing], and the support and
privacy pages in `site/`.

[plan]: docs/PRODUCT.md
[listing]: docs/APPSTORE.md
[store]: https://apps.apple.com/us/app/hold-the-exif/id6849408248
