# Agent instructions

Read [the product plan][plan] and
[the build handoff][setup] before
writing app code. The next PR imports
and configures Gastly92/ios-template;
keep it separate from product changes.

Follow [REVIEWING.md](REVIEWING.md).
Only the maintainer merges.
Do not register Apple identifiers,
publish, or start TestFlight unless the
maintainer asks. Never request keys or
secrets in chat.

Use synthetic media in tests. Do not
commit user photos or their metadata.
Do all inspection and export on-device.
Do not send media, filenames, or
metadata to logs, telemetry, or servers.

[plan]: docs/PRODUCT.md
[setup]: docs/BUILD-HANDOFF.md
