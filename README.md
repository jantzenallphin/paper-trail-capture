# Paper Trail Capture

iOS companion app for the [paper-trail](https://github.com/jantzenallphin/paper-trail)
journal-import pipeline. It scans pages with VisionKit's document scanner, saves
them as sequential JPEGs in a per-session folder, and AirDrops the folder to your
Mac. The app deliberately knows nothing about paper-trail's directory layout — it
just produces a folder of numbered `NNN.jpg` files that you file manually after AirDrop.

## Why it exists

paper-trail turns photos of handwritten journal pages into committed markdown. Two
needs drive this companion:

- **Immediate:** build the 12-image OCR eval set requested in
  [paper-trail issue #4](https://github.com/jantzenallphin/paper-trail/issues/4).
- **Long-term:** routine notebook capture, per
  [`docs/v2-features.md` item #6](https://github.com/jantzenallphin/paper-trail/blob/main/docs/v2-features.md)
  (mobile capture app integration).

A secondary, equally important goal is learning iOS development end-to-end: SwiftUI,
VisionKit, code signing, and free-provisioning sideload with its 7-day re-sign cadence.

## Requirements

- Apple Silicon Mac
- Xcode 26 or later (the project targets **iOS 26.0**)
- iPhone running **iOS 26 or later** (VisionKit's document scanner needs a real
  device — it does not run in the Simulator)
- A free Apple ID (no paid Apple Developer Program membership required)
- A USB-C / Lightning cable for the first deploy

## Build & sideload (first time)

1. Clone the repo and open the project:
   ```bash
   git clone https://github.com/jantzenallphin/paper-trail-capture.git
   open "paper-trail-capture/Paper Trail Capture/Paper Trail Capture.xcodeproj"
   ```
2. In Xcode, select the project (blue icon) → **Signing & Capabilities** → set
   **Team** to your personal Apple ID. Leave **Automatically manage signing** checked.
   The bundle identifier is `com.jantzenallphin.paper-trail-capture`.
3. Plug in your iPhone and pick it as the run destination in the top toolbar.
4. Press **⌘R** (Build & Run).
5. The first run fails with *"Could not launch — your developer is not trusted."*
   On the iPhone: **Settings → General → VPN & Device Management → Developer App →**
   tap your Apple ID → **Trust**.
6. Press **⌘R** again. The app launches.

## Re-sign every 7 days

Free provisioning certificates expire after 7 days. To refresh: plug in the iPhone,
press **⌘R** from Xcode. That's it — no need to re-trust the certificate. Takes about
two minutes. Your capture sessions live in the app sandbox and survive re-deploys.

## Usage

1. Open the app → tap **New Session** (it's created with a default name like
   `session-2026-06-30-143215` and opens automatically).
2. Tap **Scan Pages** → grant camera permission on first use → scan one or more pages
   in a single trip (the scanner auto-detects edges and corrects perspective).
3. Tap **Save** in the scanner → the pages appear as thumbnails.
4. Tap **Scan Pages** again anytime to append more; numbering continues from where it
   left off.
5. Rename the session by editing the name field at the top.
6. Tap the **•••** menu → **Share Session** → **AirDrop** → select your Mac.

## Mac-side filing

The AirDropped folder lands in `~/Downloads/<session-name>/` with `001.jpg`,
`002.jpg`, … in capture order.

- **For the OCR eval set (issue #4):** move the folder's images into
  `paper-trail/evals/agent1_ocr/images/` and rename `001.jpg`–`012.jpg` →
  `01.jpg`–`12.jpg`.
- **For routine capture:** move the folder into paper-trail's `inbox/`.

## Known limitations

- **7-day re-sign cadence** (free Apple ID). Set a weekly reminder.
- **3-app sideload cap** on a free Apple ID. If you hit it, delete an app under
  **Settings → General → VPN & Device Management**.
- No iCloud sync (the entitlement needs a paid membership). iPhone only.
- No per-page edit / delete / reorder, no PDF export (see the roadmap in
  `IMPLEMENTATION_PLAN.md`).

## Architecture

- **SwiftUI + VisionKit**, no external dependencies.
- **Files-based persistence.** Each session is a folder under the app's
  `Documents/sessions/`; pages are zero-padded `NNN.jpg` files inside it. The folder
  tree *is* the model — there is no database and no metadata sidecar.
- **`SessionStore`** (`@Observable`, MainActor) is the single source of truth for the
  UI: it does all folder CRUD, JPEG encoding at quality 0.9, and page numbering
  (`MAX(existing) + 1`).
- **Thumbnails** are downsampled with ImageIO off the main actor, so a grid of
  multi-megapixel scans stays memory-flat.

Source layout (under `Paper Trail Capture/Paper Trail Capture/`):

| Path | Role |
|---|---|
| `Paper_Trail_CaptureApp.swift` | `@main` entry point |
| `ContentView.swift` | Owns the store, hosts the `NavigationStack` |
| `Models/Session.swift` | Immutable snapshot of one session folder |
| `Services/SessionStore.swift` | File-system CRUD, JPEG encoding, page counter |
| `Views/DocumentScannerView.swift` | VisionKit scanner wrapped for SwiftUI |
| `Views/SessionListView.swift` | Launch screen: session list + New |
| `Views/SessionDetailView.swift` | Name, thumbnail grid, scan / share / delete |
| `Views/PageThumbnail.swift` | Memory-safe downsampled page thumbnail |
| `Views/ShareSheet.swift` | `UIActivityViewController` wrapper for AirDrop |

## License

[MIT](LICENSE).
