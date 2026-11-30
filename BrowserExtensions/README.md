# Chromium port (Chrome / Edge / Brave)

The Safari extension is the reference implementation. This folder carries the
Chromium build of the same feature set: right-click a single image, or use the
toolbar popup to select several images on the page and send them to ImageGallery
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

`picker.js`, `picker.css`, `background.js`, `popup.html`, `popup.css`, `popup.js` and `scanner.js` are byte-identical to the Safari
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
3. The card should show `hfmapfigicjgmgaahobaiipdmlcdipfl`, the ID the installer
   registered. It is derived from the pinned key, so it does not depend on where
   the folder sits.

If the card shows a different ID, the manifest's `key` is missing or unreadable;
register whatever the card shows to unblock the current session:

```sh
scripts/install-chrome-native-host.py --extension-id <id-on-card>
```

`--browser` accepts `chrome`, `chrome-beta`, `chrome-canary`, `chromium`,
`edge`, `brave`, or `all`. `--dry-run` prints the manifests without writing
them; `--uninstall` removes them.

### Why the ID is stable now

An unpacked extension with no signing key is identified by the SHA-256 of its
absolute path (first 32 hex digits, nibbles mapped 0-9a-f → a-p). That made the
ID a function of where the app happened to live: every rebuild into a new
DerivedData folder, or any drag of `ImageGallery.app`, produced a new ID and
silently invalidated the `allowed_origins` already written into each browser's
host manifest — the extension then failed with `hostForbidden` while everything
looked installed.

`manifest.json` therefore pins a public `key`, and Chromium derives the ID from
that key instead of the path. The ID is now
`hfmapfigicjgmgaahobaiipdmlcdipfl` wherever the extension is loaded from, so a
moved or rebuilt app keeps working. Both the app
(`ChromiumHostManifest.extensionIdentifier`) and
`scripts/install-chrome-native-host.py` read the key out of the manifest and
reproduce the derivation; a contract test pins the golden value on both sides.

### The store identity, when it differs

`ChromiumHostManifest.storeIdentifier` — mirrored by `STORE_EXTENSION_ID` in
`scripts/install-chrome-native-host.py`, with a contract test keeping the two
equal — stays empty while no listing exists. A store build keeps the `key`
shipped in the package, so the store ID is normally the same string and the host
manifest needs nothing extra.

Fill it in only when the item's dashboard reports a different ID. The host then
admits both identities in one `allowed_origins` list, because Chromium keeps a
single registration per browser and the store build and an unpacked build of the
same extension have to share it. An existing manifest that admits only one of
them is reported as outdated until it is rewritten, instead of failing every
send with `hostForbidden`.

The matching private key is **not** in the repository — unpacked loading never
needs it. Keep it somewhere safe before publishing a `.crx` or a store build
that reuses this identity; without it, signing produces a different ID and every
`allowed_origins` entry must be rewritten.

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
caller checks `accepted`. A batch goes through one `runtime.connectNative` port
instead of one process per image, which keeps a 20-image pick to a single host
launch; the per-message call remains as the fallback for browsers without
ports, and for the single right-click path. The host answers every frame, so a
disconnect is the port's form of a thrown send and fails the rest of the batch
at once. `nativeReplyDeadline` bounds a stuck host, because a port has no
timeout of its own. `scripts/tests/test_web_extension_contracts.py` reads
both the script and the handlers to keep that pair aligned; the runtime harness
additionally pins `accepted: false` as "not sent", `pageURL` as omitted (not
`null`) when a page exposes no routable address, and one port per batch.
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
- publish the extension to the Chrome Web Store, which signs it with the store's
  own key. The pinned `key` keeps the ID stable for unpacked loads; a store
  build must either reuse the same key pair or record the listing's ID in
  `storeIdentifier` so the host admits it (see above).

`scripts/package-chrome-extension.sh` builds the upload and refuses the four
rejections that only surface after a review cycle. The listing copy, permission
justifications, privacy-policy text and the post-upload ID check live in
`docs/store/`.

## Verification

```sh
scripts/build-native-host.sh                 # swiftc build, no Xcode project
python3 scripts/tests/native_host_runtime_test.py   # protocol matrix + real binary
python3 -m unittest discover -s scripts/tests
```

The runtime test compiles the protocol sources with swiftc and drives them over
real stdin frames; it never launches the app, because it stubs the final
`NSWorkspace.open` call and only asserts the reconstructed destination URL.
