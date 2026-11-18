# Chromium port (Chrome / Edge / Brave)

The Safari extension is the reference implementation. This folder carries the
Chromium build of the same feature set: right-click a single image, or use the
toolbar button to pick several images on the page and send them to ImageGallery
for one confirmation.

```
BrowserExtensions/Chrome/
  manifest.json     # MV3, service_worker entry point
  background.js     # mirrored from ImageGallerySafariExtension/Resources
  picker.js         # mirrored
  picker.css        # mirrored
NativeHost/ChromeNativeHost/
  NativeMessageFraming.swift  # 4-byte little-endian length prefix + UTF-8 JSON
  WebImportMessageHandler.swift  # strict message → imagegallery:// route
  main.swift        # stdio loop, opens the route through LaunchServices
```

## Why the extension files are mirrored

`picker.js`, `picker.css` and `background.js` are byte-identical to the Safari
copies and are not edited here. Edit
`ImageGallerySafariExtension/Resources/<file>`, then re-run:

```sh
scripts/sync-browser-extensions.sh
```

`scripts/tests/test_browser_extension_contracts.py` fails when a mirror drifts,
so the two extensions cannot silently diverge. Only `manifest.json` differs,
because Chromium declares a service worker where Safari declares background
scripts.

Both browsers are served by one copy of the script because it resolves its API
namespace once (`browser` on Safari, `chrome` on Chromium) and sends the same
native-message payload the app already parses.

## In-app entry point

**Settings → Browser** has one **Install Extension** button per browser, which
opens a step-by-step install panel. Every step the app can finish alone runs as
soon as the panel opens; the rest say exactly what is left for you.

What the panel actually automates:

- **Safari** — the extension already sits in the app bundle, so the panel only
  reports its real state (`SFSafariExtensionManager`) and opens the Safari
  extension pane (`SFSafariApplication.showPreferencesForExtension`). Apple
  requires the person to flip that switch; the app never tries to.
- **Chromium** — the extension folder ships as
  `Contents/Resources/Chrome`, so the panel reveals it in Finder, copies the
  path, and opens `chrome://extensions/` in each detected browser (Chrome, Edge,
  Brave, Vivaldi, Chromium).
- **Native host** — the panel can register `NativeMessagingHosts/<host>.json`
  itself, after one authorization: the manifest lives under
  `~/Library/Application Support/<vendor>/`, which a sandboxed app cannot write
  on its own, so the person picks that folder once in a system panel and the app
  keeps a security-scoped bookmark for later repairs. The host binary itself is
  built as a real Xcode target (`ImageGalleryNativeHost`) and copied into
  `Contents/Helpers/`, so there is nothing to compile by hand.

### Why both hand-offs copy the *parent* path

A macOS directory chooser — ours and Chromium's "Load unpacked" panel alike —
cannot select the folder it is currently showing: with nothing selected the
confirm button stays disabled, and the only rows that respond are that folder's
children. Pointing either panel at the folder itself therefore makes the one
correct answer unclickable, which is what "cannot choose the target folder"
looks like from the outside.

So the grant panel opens on `…/Application Support/Google` (with hidden files
shown, since `~/Library` is hidden, and with "New Folder" enabled for a browser
that has never been launched), and the copied hand-off path is the extension
folder's parent. A selection that is still wrong re-opens the panel with the
exact expected path in the message instead of ending the flow.


What stays manual, and why:

| Step | Why the app cannot do it |
|---|---|
| Turn the Safari extension on | Safari only accepts the switch from the person |
| "Load unpacked" in a Chromium browser | Browsers refuse out-of-process extension installs |
| Authorize the host folder once | Sandbox denies writes to `~/Library/Application Support` |

The installer below remains the scriptable equivalent for CI or for a checkout
where the app was never launched.

## Install for local testing

```sh
# 1. Mirror the shared files (only needed after editing the Safari sources).
scripts/sync-browser-extensions.sh

# 2. Build the native host and register it with the browser.
scripts/install-chrome-native-host.py --browser chrome
```

Then load the extension:

1. Open `chrome://extensions`, enable **Developer mode**.
2. **Load unpacked** → select `BrowserExtensions/Chrome`.
3. Copy the 32-character ID shown on the card and compare it with the
   `chrome-extension://…` value in the host manifest printed by the installer.

If the IDs differ, register the shown ID and reload the extension:

```sh
scripts/install-chrome-native-host.py --extension-id <id-on-card>
```

`--browser` accepts `chrome`, `chrome-beta`, `chrome-canary`, `chromium`,
`edge`, `brave`, or `all`. `--dry-run` prints the manifests without writing
them; `--uninstall` removes them.

### Why the ID has to be confirmed

An unpacked extension has no signing key, so Chromium derives its ID from the
SHA-256 of the absolute extension path (first 32 hex digits, nibbles mapped
0-9a-f → a-p). The installer reproduces that derivation, but the result changes
if the folder moves — for example after a fresh clone into a different
directory. `chrome://extensions` is authoritative; `--extension-id` exists so a
moved checkout takes one flag instead of a code change.

## Security posture

The port does not widen the trust boundary that `SECURITY.md` describes:

- No `host_permissions`. Page injection still requires the toolbar click
  (`activeTab`), and the picker still performs no network request.
- The native host cannot download. It validates `imageURL` / `pageURL` /
  `batchId` exactly as `SafariWebExtensionHandler` does, reusing
  `Shared/RemoteImageHostPolicy.swift`, then hands over an
  `imagegallery://web-import` URL. The app re-parses that route strictly and
  still waits for explicit user confirmation before any download or write.

### Message contract

The only keys that may cross the process boundary are the three the handlers
whitelist — `imageURL`, `pageURL`, `batchId`. The handler rejects the whole
message on an unknown key, and `runtime.sendNativeMessage` resolves with that
rejection instead of throwing, so a key-name typo looks like success unless the
caller checks `accepted`. `scripts/tests/test_web_extension_contracts.py` reads
both the script and the handlers to keep that pair aligned; the runtime harness
additionally pins `accepted: false` as "not sent" and `pageURL` as omitted (not
`null`) when a page exposes no routable address.
- Chromium starts the host only for extensions listed in `allowed_origins`, and
  the host is a plain stdio tool with no listener and no privileged helper.
  Launching it by hand grants no capability beyond `open imagegallery://…`,
  which any local process can already do.

## Distribution notes

Local testing runs the host from `build/NativeHost/`. A shipped build should:

- sign the host binary and place it inside the app bundle
  (`ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost`) so the manifest
  points at a stable, notarized path instead of a build directory;
- register the host from the app on first launch, or ship an installer that
  writes the manifest for the browsers the user actually has;
- publish the extension to the Chrome Web Store, which replaces the
  path-derived ID with the store-assigned one — the installer then needs that
  fixed ID, so `allowed_origins` is updated at release time rather than derived
  from a folder path.

## Verification

```sh
scripts/build-native-host.sh                 # swiftc build, no Xcode project
python3 scripts/tests/native_host_runtime_test.py   # protocol matrix + real binary
python3 -m unittest discover -s scripts/tests
```

The runtime test compiles the protocol sources with swiftc and drives them over
real stdin frames; it never launches the app, because it stubs the final
`NSWorkspace.open` call and only asserts the reconstructed destination URL.
