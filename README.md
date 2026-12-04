# QR Pocket

[English](README.md) | [简体中文](README.zh-CN.md)

A local-first QR code library for the macOS menu bar. Save links and text, organize them into groups, and display a QR code whenever you need it. Includes a fixed URL encoder/decoder panel and the `qrcli` command-line tool.

Built with **SwiftUI / AppKit and a Rust development launcher**, using Apple's Core Image for QR generation. No WebView, local server, account, network connection, or third-party runtime dependencies. Requires **macOS 13 or later**. The app interface is currently in Chinese.

## Features

- **Menu bar access**: search saved records, display QR codes, and copy images or original content. Closing the library window keeps the app running.
- **Organized library**: create, edit, duplicate, delete, and search records by name, content, notes, or group. Filters show All, Ungrouped, and named groups; groups exist as long as records use them.
- **Live preview and PNG export**: supports Unicode and emoji; QR codes always use black modules on a white background, including in dark mode.
- **URL encoding and decoding**: a fixed panel on the right of the workspace supports JavaScript `encodeURIComponent` and `decodeURIComponent` semantics, with explicit copy or apply-to-draft actions. Switching records preserves the tool input and mode.
- **Native CLI**: manage the same library, retrieve saved URLs, export PNGs, or render QR codes in an ANSI terminal.
- **Safe local persistence**: atomic JSON writes, draft protection, and stale-write detection between the app and CLI. No business limit on record count.

## Install

1. Download the ZIP for your Mac from [GitHub Releases](https://github.com/TaylorPzreal/qr-pocket/releases): `arm64` for Apple Silicon, `x86_64` for Intel.
2. Extract it and move **QR Pocket.app** to `/Applications`.
3. Open the app and click the QR icon in the menu bar. Startup does not open a Settings or library window and does not add a Dock icon.

**Signing notice:** packages currently use ad-hoc signing, not Developer ID signing or Apple notarization. macOS may block a downloaded app. Only open software you trust; see [Apple's guidance](https://support.apple.com/en-us/102445). These builds are not notarized distribution packages.

To install the global CLI after moving the app:

```bash
sudo bash "/Applications/QR Pocket.app/Contents/Resources/install-cli.sh"
qrcli --help
```

The installer creates `/usr/local/bin/qrcli` as a symlink to the app's bundled executable. It does not modify your library or shell configuration, and refuses to replace a different existing command. Reinstalling the same link is safe. Replacing the app at the same location also updates the CLI.

For a user-local installation without `sudo`:

```bash
bash "/Applications/QR Pocket.app/Contents/Resources/install-cli.sh" "/Applications/QR Pocket.app" "$HOME/.local/bin"
# Add this to ~/.zshrc if needed:
export PATH="$HOME/.local/bin:$PATH"
```

## Usage

Open the library from the menu bar, create a record, and save it. Only saved records appear in quick access. Use `Command-N` to create, `Command-S` to save, `Command-W` to close the window without quitting, and `Command-H` to hide the app. Reopen the library from the menu bar. Unsaved QR drafts are protected by save/cancel/discard prompts when switching records or quitting. Closing the window preserves drafts in the current process, but restarting does not restore unsaved drafts or encoder input.

Use the fixed URL tool on the right of the QR workspace and choose Encode or Decode. Encoding preserves `A-Z a-z 0-9 - _ . ! ~ * ' ( )`, encodes spaces as `%20` rather than `+`, and encodes complete URL separators too. For example:

```text
https://example.com/?q=hello world
https%3A%2F%2Fexample.com%2F%3Fq%3Dhello%20world
```

The result is usually suitable as a parameter inside another URL, not as a directly navigable URL. Encoding an existing `%` produces `%25`. Applying the result replaces only draft content, preserves its name/group/notes, and does not save automatically. The tool input and mode survive switching records, creating drafts, closing the window, and hiding the app within the current process; they are not persisted. Decoding processes `%XX` as UTF-8, preserves `+`, and rejects malformed escapes and invalid UTF-8. Errors leave the draft unchanged. Results over 2,000 UTF-8 bytes can be copied but cannot be applied to a QR draft.

### CLI

```bash
qrcli add --name 'Staging' --content 'https://example.com/?q=hello' --group 'Work' --notes 'QA environment'
qrcli list
qrcli list --group 'Work' --query 'Staging'
qrcli groups
# Replace UUID with the full ID returned by add/list:
qrcli edit UUID --name 'Production' --group 'Personal'
qrcli edit UUID --group ''            # Move to Ungrouped
qrcli get UUID                       # Original content, without an added newline
qrcli get UUID --json                 # Complete record
qrcli get UUID --terminal             # ANSI black/white QR code with quiet zone
qrcli get UUID --png ~/Desktop/qr.png
qrcli delete UUID                    # Immediate deletion; no confirmation
```

Running `qrcli` without arguments shows help, not the GUI. `add`, `edit`, `list`, and `groups` output JSON. Errors go to stderr with a nonzero exit status. Edits update only explicitly supplied fields. Quote values containing spaces or shell metacharacters.

`get` returns the stored URL or text; this app does not host QR images or generate public image URLs. Terminal rendering requires ANSI background colors and sufficient terminal width.

Use an isolated library for experiments:

```bash
qrcli --library /tmp/qr-pocket-demo/library.json add --name demo --content 'https://example.com'
qrcli --library /tmp/qr-pocket-demo/library.json list
# Applies to both GUI and CLI; --library takes precedence over the environment:
QR_POCKET_LIBRARY=/tmp/qr-pocket-demo/library.json cargo run
```

## Data and Upgrades

The default library is stored separately from the app:

```text
~/Library/Application Support/QR Pocket/library.json
```

- Updating/rebuilding the app, reinstalling `qrcli`, or restarting does **not** clear saved records. Changing the library path selects a different file; it does not delete the default library.
- The versioned JSON contains UUIDs, names, original content, notes, optional groups, and creation/update times. Content is preserved exactly; names are trimmed. Name and content must not be blank. Content is limited to **2,000 UTF-8 bytes per record**, not 2,000 characters. Duplicate content is allowed; saved records move to the top.
- Existing v1 records without `group` load as Ungrouped. The document remains `{ "version": 1, "records": [...] }`. Read-only commands do not rewrite it. Older app versions may drop group fields when saving: avoid editing with older versions or running them concurrently.
- Corrupt files, duplicate IDs, and unknown versions are rejected, not treated as an empty library. Writes are disabled on load failure; back up the file before repair and use the error screen's retry action afterward.
- App and CLI commits use a shared lock file and snapshot validation. The GUI refreshes external changes when opening the popover/window without unsaved edits; there is no manual reload button and refresh does not clear or write data. On a stale-write conflict, copy your unsaved content before discarding it and restarting to load the latest records.

**Backups are manual.** Quit the app and stop CLI writes, then copy the entire `library.json` to a safe location. Restore it at the same path with the app closed. Dates use Foundation's default encoding, not ISO 8601 strings; migrate the whole file rather than assembling records manually. Data is plaintext: do not store secrets. PNG export is not a library backup.

## Build from Source

Requirements: macOS 13+, Rust/Cargo 1.83+, and Xcode / Command Line Tools with Swift 5.9+. Build natively on the target architecture; cross-compilation is unsupported.

```bash
xcode-select --install  # Only if Apple developer tools are missing
cargo run              # Build and start the menu bar app
cargo build --locked   # Build without opening it
cargo run -- --help
cargo run -- --native-path
```

Development CLI entry points: `cargo run -- <command>` or `swift run --package-path native qrcli <command>`.

### Build an App or Release ZIP

```bash
bash scripts/bundle-macos.sh   # dist/QR Pocket.app
open "dist/QR Pocket.app"
bash scripts/release-macos.sh  # App + architecture-specific ZIP + SHA-256 checksum
# Optional: validate a release tag against Cargo.toml before building:
bash scripts/release-macos.sh v0.1.0
```

For version `0.1.0` on Apple Silicon, release outputs are:

```text
dist/QR Pocket.app
dist/QR-Pocket-0.1.0-macos-arm64.zip
dist/QR-Pocket-0.1.0-macos-arm64.zip.sha256
```

Verify a downloaded archive from its directory with `shasum -a 256 -c QR-Pocket-0.1.0-macos-arm64.zip.sha256`.

The bundle includes the native GUI, standalone `qrcli`, installer, resources, and an icon generated from `native/Sources/assets/logo.webp`. Packaging signs and verifies the app before archiving. Bundle versions and archive names come from `Cargo.toml` through `scripts/version.sh`; release packaging accepts numeric `X.Y.Z` versions only. Outputs are single-architecture, not universal binaries, and do not require Rust, Swift development tools, or the source checkout to run.

**Do not distribute `target/release/qrcode-manager`.** It is a development launcher containing a build-specific path. Distribute the bundled app/ZIP instead. Rebuild and relaunch after source changes.

## GitHub Actions and Releases

The checked-in [Build and Release workflow](.github/workflows/build-release.yml) requires no custom secrets for the current ad-hoc-signed packages:

| Trigger | Result |
| --- | --- |
| Push to `main` or pull request targeting `main` | Tests, two native builds, and downloadable Actions artifacts |
| Actions → Build and Release → Run workflow on a branch | Same validation/builds; no GitHub Release |
| Push a `vX.Y.Z` tag | Same validation/builds, then a GitHub Release containing both ZIPs and checksums |

Apple Silicon uses `macos-15`; Intel uses `macos-15-intel` ([runner reference](https://github.com/actions/runner-images)). Both builds must pass before publication. Artifacts are retained for 14 days; published Release assets remain until removed. Builds have read-only repository permissions; only the publication job requests `contents: write` via the built-in `GITHUB_TOKEN`. Private repositories may consume paid Actions minutes. Runner availability follows GitHub's lifecycle, so update labels when retired.

GitHub plans to retire hosted Intel macOS runners in 2027 ([announcement](https://github.com/actions/runner-images/issues/13045)); after retirement, Intel builds will require a self-hosted Mac or a revised build matrix.

### One-Time Repository Setup

1. Push this workflow and scripts to GitHub's `main` branch.
2. In **Settings → Actions → General**, enable Actions and allow the official `actions/*` actions used here. Organization policies must permit the release job's `contents: write` permission; no personal access token is needed.
3. Optionally run **Actions → Build and Release → Run workflow** on `main` to validate the setup. Download the matching architecture artifact from the completed run; it contains the ZIP and checksum.

### Publish a Version

1. Set `[package].version` in `Cargo.toml` to a new `X.Y.Z` version and run `cargo check` to update `Cargo.lock`. Commit these and the intended release changes.
2. Push the commit, then create and push its matching tag. For the current version:

```bash
git push origin main
git tag -a v0.1.0 -m 'QR Pocket 0.1.0'
git push origin v0.1.0
```

3. Watch **Actions → Build and Release**. After both architectures pass, the publication job creates the Release with generated notes and uploads four assets (two ZIPs and two checksums).

A mismatched tag fails before building. Re-running a tag workflow updates matching assets on an existing Release; it does not create another version. Do not move an already published tag; publish a new version for changes. Manual runs on a tag also follow the tag publication path. This workflow does **not** perform Developer ID signing or notarization; those require a separate certificate/credential setup before being added to CI.

## Validation

```bash
bash scripts/test-native.sh
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo test --locked
bash scripts/test-cli-install.sh
bash scripts/test-version.sh
bash -n scripts/*.sh
bash scripts/release-macos.sh
codesign --verify --deep --strict 'dist/QR Pocket.app'
git diff --check
```

Native tests cover URL encoding/decoding, validation, persistence and failure safety, group compatibility, CLI operations, stale writes, draft lifecycle, preview, and actual QR PNG decoding including Unicode. Tests use isolated temporary libraries, not your real data. Filter with `bash scripts/test-native.sh --filter AppModelTests`.

`cargo test` checks Rust test targets; it is not a substitute for native tests. App state tests are not GUI E2E tests. UI changes still need manual checks of menu bar actions, save/cancel/discard prompts, window closing/hiding and reopening, fixed URL tool input, PNG export, and light/dark layouts. Never delete real records for QA.

## Project Layout

```text
.github/workflows/build-release.yml  CI and tag-triggered releases
Cargo.toml / Cargo.lock              Rust package and release version
build.rs / src/main.rs              Native build integration and development launcher
native/Package.swift                 Swift products and test targets
native/Sources/Core/                 Library, drafts, encoding, QR rendering, CLI commands
native/Sources/App/                  SwiftUI/AppKit UI and shared AppModel
native/Sources/CLI/                  Standalone qrcli entry point
native/Tests/                       Core and app state tests
scripts/bundle-macos.sh              Build and sign the standalone app
scripts/release-macos.sh             Package a ZIP and checksum
scripts/version.sh                  Read version and validate release tags
scripts/install-cli.sh              Install the global qrcli symlink
scripts/test-*.sh                    Native, CLI installer, and version checks
docs/superpowers/                   Design and implementation notes
```

## Troubleshooting and Limitations

- **Missing Swift tools**: check `swift --version` and `xcode-select -p` to confirm the selected toolchain meets the minimum version.
- **Restricted build/test environment**: Core Image, temporary files, SwiftPM caches, or `dsymutil` may require execution permission. Run with appropriate authorization; do not weaken data protections. SwiftPM's `--disable-sandbox` does not bypass an outer execution sandbox.
- **Dense QR codes**: shorten content or export and enlarge the PNG. Quiet zones and black-on-white colors are preserved.
- **Not supported**: Linux/Windows, universal builds, QR image recognition, cloud sync, bulk library import/export, launch-at-login configuration, and automatic backups.
